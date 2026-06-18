# Step 0 — Foundation (locked decisions, schema, contracts)

**Authoritative.** Every other step must conform to this document. If a step needs to deviate,
it must call it out in its "Open questions / decisions to confirm" section rather than silently diverging.

---

## 0.1 What we are building (MVP scope)

A stage-based AI operating system for SaaS founders. The MVP must make this single loop work:

```
Founder answers diagnosis
  -> AI returns current stage + confidence + riskiest assumption + action plan
  -> Founder executes and adds evidence
  -> AI reviews evidence and updates stage/assumptions
  -> Next action plan appears
```

Everything outside this loop (deep integrations, autonomous agents, billing, large content library)
is out of scope for the MVP. Research reports (step 8) are deferrable and NOT part of this loop.

---

## 0.2 Locked technical decisions

| Area | Decision | Notes |
|---|---|---|
| Framework | **Next.js (App Router) + TypeScript** | Server Actions + Route Handlers for APIs |
| Hosting | **Vercel** | Preview + production environments |
| Database | **Supabase Postgres** | Migrations via Supabase CLI (`supabase/migrations`) |
| Auth | **Supabase Auth** (email magic link to start) | `auth.users` is the identity; `founders` holds profile |
| Authorization | **Row-Level Security (RLS) on every founder-owned table** | Policies keyed on `auth.uid()` |
| Styling | **Tailwind CSS** + a small component set (shadcn/ui acceptable) | Keep it lean |
| LLM provider | **Anthropic Claude** | The product is AI-first |
| Model — diagnosis & review (quality-critical, low volume) | **Claude Opus** (`claude-opus-4-8`) | Highest reasoning quality |
| Model — summarize/cluster (high volume) | **Claude Sonnet** (`claude-sonnet-4-6`) | Cheaper/faster |
| Structured LLM output | **Tool use / JSON schema** with server-side validation (zod) | Never trust raw model text for persisted fields |
| Validation | **zod** schemas shared between client and server | Mirror the contracts in 0.6 |
| Language of product copy | English | |

Confirm the exact current model IDs at build time; the IDs above are the latest as of this writing.

---

## 0.3 The diagnosis mechanism (THE core decision)

The original build doc never said how a diagnosis is computed. **Decision: LLM-over-cards, not a rigid
rule engine.**

How it works:

1. Load the founder's structured onboarding context (from `onboarding_responses`).
2. Retrieve candidate `knowledge_cards`. **At ~50 cards we do NOT need vector search.** Filter by
   `card_type in (stage_definition, stage_gate, evidence_strength, warning_rule)` and pass them all
   into the prompt. (Add `pgvector` later only when the card library grows into the hundreds.)
3. Call Claude (Opus) with: a diagnostician system prompt, the founder context, and the retrieved cards,
   requesting a **structured `DiagnosisResult`** via tool use / JSON schema.
4. Validate the output with zod. Persist: `diagnoses` row, the `riskiest_assumption` into `assumptions`,
   and a `timeline_events` row. Optionally store `stage_scores` (0–1 per stage) for transparency.

A lightweight deterministic guardrail layer may post-check the LLM (e.g. "claims PMF but zero retention
evidence → cap confidence"), but the primary reasoning is the LLM over the knowledge cards. This means:
**no numeric rubric is required before step 4 is buildable** — the rubric lives inside the cards + prompt.

The same pattern (retrieve cards → Claude with JSON-schema output → validate → persist) is reused by the
action-plan generator (step 6), evidence review (step 7), and research (step 8).

---

## 0.4 Canonical database schema (table inventory)

Full DDL is produced in **step1**. This is the authoritative shape; step1 elaborates columns, indexes,
constraints, and RLS policies. Do not rename or restructure these without flagging it.

**Identity & ownership**
- `founders` — 1:1 with `auth.users`. `id (= auth.uid)`, `email`, `display_name`, `created_at`.
- `startup_profiles` — a founder's startup. `id`, `founder_id → founders.id`, `name`, `one_liner`,
  `business_model` (default `saas`), `icp`, `problem`, `current_stage`, `created_at`, `updated_at`.

**Knowledge (global content; read-only to founders, writable by service role)**
- `knowledge_cards` — the seeded 50-card library. See `KnowledgeCard` contract.
- `diagnosis_questions` — the 11 onboarding questions as config/content.

**Diagnosis & context**
- `onboarding_responses` — `startup_id`, `raw_answers (jsonb)`, `structured_context (jsonb)`, `created_at`.
- `diagnoses` — see `DiagnosisResult` contract.
- `assumptions` — see `Assumption` contract.
- `evidence_items` — see `EvidenceItem` contract.

**Action & loop**
- `action_plans` — `id`, `startup_id`, `stage`, `riskiest_assumption_id`, `summary`, `status`, `created_at`.
- `tasks` — see `ActionPlanTask` contract (FK `action_plan_id`).
- `loop_cycles` — one diagnose→review cycle. `id`, `startup_id`, `diagnosis_id`, `action_plan_id`,
  `status`, `opened_at`, `closed_at`.
- `weekly_reviews` — see `WeeklyReview` contract.
- `decisions` — see `Decision` contract. **(Added per review — the weekly review asks for a decision
  but the original schema had nowhere to store it.)**

**Operating registry (SaaS plugin; added per review — flagship MVP feature missing from original doc)**
- `accounts` — vendor/account registry. `id`, `startup_id`, `vendor`, `category`, `owner`, `admin_url`,
  `login_method`, `mfa_enabled (bool)`, `renewal_date`, `monthly_cost`, `plan`, `criticality`, `notes`.
- `subscriptions` — `id`, `startup_id`, `account_id`, `plan`, `billing_cadence`, `amount`,
  `renewal_date`, `payment_method`, `status`.

**Memory & timeline**
- `memory_items` — durable extracted facts about the startup. `id`, `startup_id`, `fact`, `fact_type`
  (`profile|preference|constraint|learning`), `source` (`onboarding|evidence|review|research`),
  `confidence`, `created_at`, `archived (bool)`. (Defined explicitly — was vague in the original doc.)
- `timeline_events` — append-only activity log. `id`, `startup_id`, `event_type`, `payload (jsonb)`,
  `created_at`.

**Research (deferrable — step 8)**
- `research_reports` — see `ResearchReport` contract.

### RLS principle

- Founder-owned tables carry a `startup_id` (or `founder_id`) and get an RLS policy roughly:
  `USING (startup_id IN (SELECT id FROM startup_profiles WHERE founder_id = auth.uid()))`.
- `knowledge_cards` and `diagnosis_questions` are global: `SELECT` allowed to any authenticated user;
  `INSERT/UPDATE/DELETE` only via the service role (seeding/admin).
- Server-side AI routes use the **service role key** for writes but must always scope by the
  authenticated founder's `startup_id` (never trust a client-supplied `startup_id` without an ownership check).

---

## 0.5 Stage model (original wording — do NOT copy book content)

Use these five internal stage identifiers. The labels are generic lean-startup vocabulary; the
*definitions, gates, and scoring live in the knowledge cards* and must be written in original language.
**Do not reproduce the source book's wording, diagrams, exercises, or its specific 20-step flowchart.**

| `stage` enum value | Display label | Founder question |
|---|---|---|
| `idea_verification` | Idea Verification | Is this idea worth exploring? |
| `customer_problem_fit` | Customer–Problem Fit | Is the problem real, painful, frequent? |
| `problem_solution_fit` | Problem–Solution Fit | Does the solution match what customers want? |
| `product_market_fit` | Product–Market Fit | Are users adopting, returning, paying? |
| `transition_to_scale` | Transition to Scale | Can growth be repeatable and profitable? |

Evidence strength ladder (1–9), used by `evidence_items.strength` and diagnosis reasoning:
1 opinion · 2 founder intuition · 3 anecdote · 4 interview pattern · 5 behavioral signal ·
6 prototype commitment · 7 payment/signed intent · 8 retention/usage cohort · 9 repeatable economics.

---

## 0.6 Shared data contracts (TypeScript)

These are the cross-step contracts. Mirror them as zod schemas. `contracts.json` is the machine-readable
copy. **Any step that produces or consumes these must use exactly these shapes.**

```ts
type Stage =
  | 'idea_verification' | 'customer_problem_fit' | 'problem_solution_fit'
  | 'product_market_fit' | 'transition_to_scale';

type CardType =
  | 'stage_definition' | 'stage_gate' | 'evidence_strength' | 'interview_rule'
  | 'warning_rule' | 'saas_ops' | 'action_template';

interface KnowledgeCard {
  id: string;
  title: string;
  card_type: CardType;
  stage: Stage | null;                 // null = global/cross-stage
  principle: string;
  diagnostic_rule: string;             // how the AI should apply it
  evidence_required: string[];
  anti_pattern: string;
  suggested_actions: string[];
  source_notes: string;                // original notes/citation, not book text
  confidence: 'low' | 'medium' | 'high';
  expert_review_status: 'unreviewed' | 'reviewed' | 'approved' | 'disputed';
}

interface DiagnosisResult {
  id: string;
  startup_id: string;
  current_stage: Stage;
  confidence: number;                  // 0..1
  confidence_rationale: string;
  weakest_evidence: string;
  riskiest_assumption: string;         // text; also written to `assumptions`
  next_milestone: string;
  do_next: string[];
  do_not_do_yet: string[];
  stage_scores?: Record<Stage, number>;// optional transparency, 0..1 each
  created_at: string;
}

interface Assumption {
  id: string;
  startup_id: string;
  statement: string;
  category: 'customer' | 'problem' | 'solution' | 'channel' | 'pricing' | 'retention' | 'other';
  risk_level: 'low' | 'medium' | 'high';
  status: 'untested' | 'testing' | 'supported' | 'weakened' | 'invalidated';
  linked_evidence_ids: string[];
}

interface ActionPlanTask {
  id: string;
  action_plan_id: string;
  title: string;
  why_it_matters: string;
  stage: Stage;
  assumption_tested: string;           // assumption id or text
  success_criteria: string;
  evidence_to_collect: string[];
  timebox_days: number;
  status: 'todo' | 'in_progress' | 'done' | 'skipped';
}

interface EvidenceItem {
  id: string;
  startup_id: string;
  type: 'interview_note' | 'customer_quote' | 'metric' | 'campaign_result'
      | 'payment_signal' | 'prototype_feedback' | 'observation';
  content: string;
  linked_assumption_id?: string;
  strength: number;                    // 1..9 (see ladder)
  source?: string;
  captured_at: string;
}

interface WeeklyReview {
  id: string;
  startup_id: string;
  week_of: string;                     // ISO date of the week start
  what_i_did: string;
  evidence_collected: string;
  what_surprised_me: string;
  assumption_strengthened?: string;
  assumption_weakened?: string;
  decision?: string;                   // promoted into `decisions`
  next_focus: string;
}

interface Decision {
  id: string;
  startup_id: string;
  decision: string;
  context: string;
  rationale: string;
  based_on_evidence_ids: string[];
  decision_type: 'pivot' | 'persevere' | 'narrow' | 'pause' | 'scale' | 'research';
  revisit_date?: string;
  created_at: string;
}

interface ResearchReport {
  id: string;
  startup_id: string;
  research_type: 'market_map' | 'customer_segment' | 'competitor'
               | 'pricing' | 'channel' | 'technical_feasibility';
  research_question: string;
  key_findings: string[];
  sources: string[];
  confidence: 'low' | 'medium' | 'high';
  contradictions_unknowns: string[];
  implications: string[];
  recommended_next_action: string;
  proposed_memory_updates: string[];
}
```

---

## 0.7 The 11 onboarding questions (canonical)

1. What are you building?
2. Who is the target customer?
3. What problem are you solving?
4. Why is the problem urgent now?
5. What have you done so far?
6. What evidence do you have?
7. What is your goal for the next 30 to 90 days?
8. What assets already exist?
9. What tools and accounts have you set up?
10. What is your biggest uncertainty?
11. What constraints do you have?

Store both the raw answers and the AI-extracted structured context in `onboarding_responses`.
Question 9 ("tools and accounts") is the natural seed for the `accounts`/`subscriptions` registry.

---

## 0.8 Environment variables / secrets

```
NEXT_PUBLIC_SUPABASE_URL=
NEXT_PUBLIC_SUPABASE_ANON_KEY=
SUPABASE_SERVICE_ROLE_KEY=        # server-only; never exposed to the client
ANTHROPIC_API_KEY=                # server-only
```

Secrets live in Vercel/Supabase env config, never in code. Client may use the anon key (RLS-protected);
all AI routes and privileged writes run server-side with the service role key.

---

## 0.9 Conventions

- **Naming:** snake_case in the database, camelCase in TypeScript, kebab-case for files.
- **Migrations:** every schema change is a Supabase migration; production state is reproducible from `supabase/migrations`.
- **API responses:** `{ data, error }` shape; validate all inputs and all LLM outputs with zod.
- **AI guardrails:** never present weak evidence as strong; never recommend building when validation is
  missing; always include "what not to do yet"; keep the final stage decision reviewable by the founder.
- **IP / copyright:** all knowledge-card content and stage definitions must be written in **original
  language**. Do not copy the source book's wording, diagrams, exercises, or its proprietary 20-step
  flowchart. Citations/short notes for provenance only.
- **Definition of done per step:** acceptance criteria pass + a manual walkthrough of that step's slice
  of the loop works end to end.

---

## 0.10 Dependency order (recap)

`step1 → step2 → step3 → step4 → step5 → step6 → step7` is the critical path for the first working loop.
`step8` depends only on `step1` and is deferrable. Build and verify in this order.
