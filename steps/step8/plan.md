# Step 8 — Basic Research Report Generator (DEFERRABLE — Phase 1.5)

> **Read first:** `steps/step0-foundation/foundation.md` and `steps/step0-foundation/contracts.json`.
> This plan conforms to the locked decisions, schema, and the `ResearchReport` contract there. Any
> deviation is flagged in §11 (Open questions), never silently changed.

---

## ⚠️ Deferrability notice (read before scheduling this step)

**Step 8 is DEFERRABLE and is OFF the critical path for the first working loop.** It is Phase 1.5,
not Phase 1.

**Why it is not part of the first working loop.** The MVP exists to make exactly one loop work
(foundation §0.1):

```
diagnose → riskiest assumption → action plan → execute → capture evidence → review → next plan
```

That loop is delivered by **step1 → step2 → step3 → step4 → step5 → step6 → step7** and never
touches research. Research reports are a *desk-analysis side-channel*: they help a founder think,
but they do not produce validated evidence and they are not required for a founder to diagnose,
get a plan, execute it, capture evidence, and re-diagnose. In the original build doc, research
(step 8) was listed inline with the loop steps, which over-stated its priority; the product
blueprint correctly places research in a later phase ("MVP 1: Research and Evidence Loop", after
"MVP 0: Founder Diagnosis OS"). We keep it in the plan set but mark it clearly as scope-creep
relative to the first loop.

**It depends only on step1.** The single hard prerequisite is the `research_reports` table from
step1's schema. It does not need step2–step7 to *generate* a report. (It only becomes *valuable*
once the loop exists, because the whole point — see §0 below — is feeding results back into
assumptions/evidence/tasks/decisions/memory, which presuppose those tables and that the founder is
running the loop.)

**The precise point at which to build it.** Build step 8 **after step1–step7 are implemented and
the manual end-to-end loop walkthrough passes** (foundation §0.9 definition of done for the loop).
Concretely: once a real founder can diagnose, receive an action plan, capture evidence, run a
weekly review, and see the next plan — *then* add research as an enrichment that pours into those
same tables. Building it earlier produces reports with nowhere meaningful to land.

Everything below is the full, implementation-ready plan for when that point is reached.

---

## §0 The defining feature — research must FEED BACK into the operating system

A report on its own is just text. The reason Step 8 belongs in this product (and not in a generic
"ask an AI" box) is that **its outputs become first-class objects in the operating system, with the
founder approving each one.** This section is the spine of the step; §3–§5 implement it.

A generated `ResearchReport` carries fields that map onto OS objects. After viewing a report, the
founder opens an **"Apply to OS"** review panel and approves discrete actions. **Nothing is written
automatically** (foundation §0.9: "keep the final decision reviewable by the founder"; the
assignment: "with founder approval, not automatic"). Mapping:

| Report field | Becomes | Target table | Default on approval |
|---|---|---|---|
| `recommended_next_action` | a **task** | `tasks` (needs an `action_plan_id`) | `status='todo'`, founder edits title/timebox/success criteria |
| an `implications[]` item or `contradictions_unknowns[]` item | an **assumption** to test | `assumptions` | `status='untested'`, `risk_level` chosen by founder, `category` mapped from `research_type` |
| a `key_findings[]` item the founder wants on record | an **evidence item** (weak) | `evidence_items` | `type='observation'`, **`strength` capped at 1–2** (opinion/intuition); never customer-validated |
| the report as a whole, when it settles a strategic choice | a **decision** | `decisions` | `decision_type='research'`, `based_on_evidence_ids=[]` or the weak evidence id created above |
| `proposed_memory_updates[]` | **memory facts** | `memory_items` | `source='research'`, `fact_type` chosen by founder, `confidence` mirrors report confidence |

Hard rule carried from the guardrails: **a finding is not proof.** Any `evidence_items` row created
from a report is `strength` 1 or 2 on the 1..9 ladder (foundation §0.5) — it is desk opinion, not a
customer signal — and the UI labels it as such. This prevents research from inflating a founder's
evidence base and tricking the diagnosis (step4) into a false high-confidence stage.

`proposed_memory_updates` is the channel the foundation's `memory_items.source='research'` enum
value was created for. Each proposed fact is shown as an individually approvable checkbox; on
approval the server inserts a `memory_items` row scoped to the founder's `startup_id`.

Every applied action also writes one `timeline_events` row (`event_type` e.g.
`research_applied_task`, `research_applied_assumption`, …) so the activity log (step5 dashboard)
shows that research fed the loop.

---

## 1. Objective & scope

**Objective.** Let a founder request a **structured research report** on a bounded strategic
question, generate it with Claude (Sonnet) using the foundation's retrieve→Claude→validate→persist
pattern, view it, and **selectively push its outputs back into the operating system** (assumptions,
evidence, tasks, decisions, memory) with explicit per-item approval.

**In scope.**
- Six `research_type` values from the contract: `market_map`, `customer_segment`, `competitor`,
  `pricing`, `channel`, `technical_feasibility`.
- A request UI (pick type + write the question), a generation pipeline, a report view, and an
  **"Apply to OS"** review panel.
- Output that always matches the `ResearchReport` contract (all nine fields), validated server-side.
- Persistence to `research_reports` with RLS; the feedback writes in §0.
- Guardrails: no fabricated sources; honest confidence (capped at `medium` in MVP mode).

**Explicitly NOT in scope.**
- **Not an autonomous research agent.** No multi-step planning, no tool-calling loops, no
  self-directed crawling. One question → one report → one model call.
- **No live web search / browsing in the MVP** (see §6 decision and §11). Knowledge-only mode.
- No background jobs/queues; generation is a single request/response (synchronous server action).
- No SEO/content, legal/compliance, or fundraising research types (blueprint lists them; **out of
  contract** — adding them would change the shared `ResearchType` enum, which is forbidden here).
- No editing of an already-generated report's body (regenerate instead). No PDF/export.
- No automatic writes to the OS — approval is always required.

---

## 2. Dependencies & unblocks

**Must exist first (hard):**
- **step1** — schema + Auth + RLS, specifically the `research_reports` table and its RLS policy.
  This is the only hard dependency.

**Needed for the feedback feature to land anywhere (soft, but required for value — see deferral
notice):**
- `assumptions`, `evidence_items`, `action_plans` + `tasks`, `decisions`, `memory_items`,
  `timeline_events` (all step1 tables) — present after step1, but only *exercised by a founder*
  once step3–step7 ship. `tasks` need an `action_plan_id`, which presupposes step6.
- `startup_profiles` for founder context (step1); `knowledge_cards` for retrieval (step2) — the
  generator degrades gracefully if cards are absent but is better with them.

**This step unblocks:** the blueprint's "Research workspace" (§4.4) and the
`memory_items.source='research'` path. It is a leaf — **nothing on the critical path depends on it.**

**Schema additions this step needs in step1** (flag to step1 owner; see §11): the `research_reports`
table needs three audit/lifecycle columns beyond the contract's data fields — `report_mode`,
`model`, `status` — listed in §3.

---

## 3. Database design

Touches one new table (defined in step1) and writes into existing tables during the apply step.
No schema changes beyond what is listed here; the contract data fields are authoritative.

### 3.1 `research_reports` (owned by this step; DDL produced in step1)

Columns = the `ResearchReport` contract (foundation §0.6) + server audit/lifecycle fields:

| Column | Type | Notes |
|---|---|---|
| `id` | `uuid` PK | `default gen_random_uuid()` |
| `startup_id` | `uuid` NOT NULL | FK → `startup_profiles.id`; **set from authed founder**, never the client |
| `research_type` | `text` NOT NULL | CHECK in the 6 `ResearchType` values |
| `research_question` | `text` NOT NULL | |
| `key_findings` | `jsonb` NOT NULL | `string[]` |
| `sources` | `jsonb` NOT NULL | `string[]` (may be `[]`) |
| `confidence` | `text` NOT NULL | CHECK in (`low`,`medium`,`high`); MVP clamps to ≤ `medium` |
| `contradictions_unknowns` | `jsonb` NOT NULL | `string[]`, non-empty |
| `implications` | `jsonb` NOT NULL | `string[]` |
| `recommended_next_action` | `text` NOT NULL | |
| `proposed_memory_updates` | `jsonb` NOT NULL | `string[]` (may be `[]`) |
| `report_mode` | `text` NOT NULL | CHECK (`knowledge_only`,`web_search`); MVP always `knowledge_only` |
| `model` | `text` NOT NULL | e.g. `claude-sonnet-4-6` (auditability) |
| `status` | `text` NOT NULL | CHECK (`generated`,`applied`,`dismissed`); default `generated` |
| `created_at` | `timestamptz` NOT NULL | `default now()` |

> Storing the array fields as `jsonb` matches the foundation's `raw_answers (jsonb)` /
> `structured_context (jsonb)` convention. Alternatively normalize findings into child rows — **not**
> for the MVP; the contract is a flat report and jsonb keeps it one row.

**Indexes:** `(startup_id, created_at desc)` for the list view; `(startup_id, research_type)` for
filtering.

**RLS** (foundation §0.4 principle):
```sql
-- SELECT / INSERT / UPDATE / DELETE for the owner only
USING (startup_id IN (SELECT id FROM startup_profiles WHERE founder_id = auth.uid()))
WITH CHECK (startup_id IN (SELECT id FROM startup_profiles WHERE founder_id = auth.uid()))
```
Server AI routes use the service-role key for writes but **always** re-derive `startup_id` from the
session and verify ownership before inserting (never trust a client `startup_id`).

### 3.2 Tables written during "Apply to OS" (existing; no schema change)

`assumptions`, `evidence_items`, `tasks`, `decisions`, `memory_items`, `timeline_events` — written
exactly per their contracts in §0. Each insert is scoped by `startup_id` and ownership-checked.
A successful apply flips `research_reports.status` → `applied`.

---

## 4. API / server design

App Router. **Generation is a Server Action** (single round-trip, no client polling). **Reads and
the apply mutation are Route Handlers** so the report view and apply panel are simple `fetch`
calls. All responses use the foundation's `{ data, error }` shape. All inputs and the LLM output are
validated with shared zod schemas mirroring the contracts.

### 4.1 Generate — Server Action `generateResearchReport`

`app/(app)/research/actions.ts`

```ts
'use server';
// input (zod: GenerateResearchInput)
type GenerateResearchInput = {
  startupId: string;            // verified against session; ignored if not owned
  researchType:                 // ResearchType enum
    | 'market_map' | 'customer_segment' | 'competitor'
    | 'pricing' | 'channel' | 'technical_feasibility';
  researchQuestion: string;     // 12..400 chars, trimmed
};
// returns { data: ResearchReportRow } | { error: { code, message } }
```

Pipeline (the foundation pattern — see §6 for prompt/model detail):
1. **AuthN/AuthZ** — get session; load the founder's `startup_profiles`; confirm `startupId` belongs
   to them. Reject otherwise (`error.code='forbidden'`).
2. **Validate input** with `GenerateResearchInput` zod schema. Enforce a length window and basic
   sanity (non-empty question). Reject with `error.code='invalid_input'`.
3. **Rate-limit / cost guard** — cap generations per founder per day (e.g. 10) and reject duplicates
   of an in-flight identical request (debounce). `error.code='rate_limited'`.
4. **Retrieve** context: the startup profile, up to N (~12) relevant `knowledge_cards`
   (filter by `card_type` and matching/`null` `stage`; no vector search at ~50 cards, per
   foundation §0.3), and the most recent ~15 non-archived `memory_items`.
5. **Generate** — call Claude **Sonnet** (`claude-sonnet-4-6`) with the §6 system prompt + rendered
   user context + the `emit_research_report` tool (schema = the report contract). `report_mode =
   'knowledge_only'`.
6. **Validate output** — parse the tool input with the shared `ResearchReport` zod schema. On
   failure, one bounded repair retry (re-prompt with the validation error); if it still fails,
   `error.code='generation_failed'`.
7. **Guardrail clamps (deterministic, post-model):**
   - `confidence`: if model returned `high` in knowledge-only mode → clamp to `medium` and record
     it.
   - `sources`: drop/flag any entry that does not start with `Model knowledge:` **and** looks like a
     fabricated citation (contains `http`, a bare domain, a 4-digit year, or "et al."). Knowledge-
     only sources must be self-labeled; a fabricated-looking one is removed rather than shown.
   - `contradictions_unknowns`: if empty, fail validation (the schema requires ≥1) → repair retry.
8. **Persist** — insert the `research_reports` row (service role, scoped `startup_id`),
   `status='generated'`, plus a `timeline_events` row (`event_type='research_generated'`).
9. **Return** the row.

**Errors** return `{ data: null, error: { code, message } }`. Codes: `forbidden`, `invalid_input`,
`rate_limited`, `generation_failed`, `internal`.

### 4.2 List & read — Route Handlers

- `GET /api/research?startupId=…` → `{ data: ResearchReportRow[] }` (RLS-scoped, newest first).
- `GET /api/research/[id]` → `{ data: ResearchReportRow }` or `error.code='not_found'`.

### 4.3 Apply to OS — Route Handler `POST /api/research/[id]/apply`

This is the feedback engine (§0). The client sends the founder's approved selections; the server
performs the writes transactionally and flips report `status`.

```ts
// request body (zod: ApplyResearchInput)
type ApplyResearchInput = {
  tasks?: Array<{                       // from recommended_next_action (founder may edit)
    actionPlanId: string;               // an existing action_plans.id (required to create a task)
    title: string; whyItMatters: string; stage: Stage;
    assumptionTested: string; successCriteria: string;
    evidenceToCollect: string[]; timeboxDays: number;
  }>;
  assumptions?: Array<{                 // from implications/contradictions chosen by founder
    statement: string;
    category: 'customer'|'problem'|'solution'|'channel'|'pricing'|'retention'|'other';
    riskLevel: 'low'|'medium'|'high';
  }>;
  evidenceItems?: Array<{               // from key_findings (weak by construction)
    content: string;
    strength: 1 | 2;                    // SERVER REJECTS > 2 for research-sourced evidence
    linkedAssumptionId?: string;
  }>;
  decision?: {                          // optional: the report settled a choice
    decision: string; context: string; rationale: string;
    basedOnEvidenceIds: string[]; decisionType: 'research';
    revisitDate?: string;
  };
  memoryUpdates?: Array<{               // from proposed_memory_updates, individually approved
    fact: string;
    factType: 'profile'|'preference'|'constraint'|'learning';
  }>;
};
// returns { data: { created: { tasks, assumptions, evidenceItems, decision, memoryUpdates },
//                   reportStatus: 'applied' } } | { error }
```

Server behavior:
1. Authorize the report (RLS owner check by `id` → `startup_id`).
2. Validate body; **enforce the evidence-strength cap** (`strength ∈ {1,2}`; reject otherwise with
   `error.code='evidence_strength_too_high'`). For `decision`, force `decision_type='research'`.
   For memory, force `source='research'`.
3. Insert each approved object into its table, scoped to `startup_id`. Memory `confidence` mirrors
   the report's `confidence`.
4. Write a `timeline_events` row per applied kind.
5. Set `research_reports.status='applied'`. (Idempotency: re-applying is allowed but the UI guards
   against duplicate inserts by tracking which items were already applied; minimally, the report can
   only transition `generated → applied` once unless the founder explicitly applies more.)
6. Return what was created.

`POST /api/research/[id]/dismiss` → sets `status='dismissed'` (founder decided the report was not
useful); no writes.

---

## 5. UI design

Lives in the blueprint's **Research workspace**. Three surfaces. Tailwind + the lean component set.

### 5.1 Request a report — `/research/new`
- **Type picker:** six cards (`market_map`, `customer_segment`, `competitor`, `pricing`, `channel`,
  `technical_feasibility`), each with a one-line description and an example question.
- **Question field:** single textarea ("Ask one bounded question"), 12–400 chars, live counter;
  placeholder changes with the chosen type.
- **Mode banner (honesty up front):** a small, non-dismissable note — *"MVP research uses the
  model's general knowledge, not live web search. Treat findings as a starting hypothesis, not
  proof."* Reinforces §6 and the guardrails.
- **Submit** → calls `generateResearchReport`. **States:** empty (type not chosen → submit disabled),
  loading (spinner + "Researching…", typically a few seconds; disable resubmit), error (show
  `error.message`, allow retry), success (route to the report view).

### 5.2 View a report — `/research/[id]`
Renders all nine contract fields in fixed, scannable sections:
- Header: `research_type` chip + `research_question` + a **confidence badge** (low/medium, colored
  honestly — never green-for-high in MVP) + the mode note.
- **Key findings** (list). **Implications for your startup** (list, visually primary — this is the
  "so what"). **Contradictions & unknowns** (list, styled as cautions). **Sources** (list; renders
  the `Model knowledge:` prefix plainly; if empty, "No external sources — model knowledge only").
- **Recommended next action** (callout). **Proposed memory updates** (list, each as a checkbox
  preview of what could be saved).
- Primary CTA: **"Apply to operating system"** → opens the apply panel (§5.3). Secondary:
  "Dismiss", "Run another".

### 5.3 Apply to OS panel — the feedback UI (`/research/[id]` → modal/drawer)
The most important screen. The founder converts report outputs into OS objects, **approving each**:
- **Create task** (from `recommended_next_action`): pre-filled `title`/`whyItMatters`; founder picks
  the target **action plan** (dropdown of existing `action_plans`; if none exists, show
  "Create a plan first" linking step6), edits `successCriteria`, `evidenceToCollect`, `timeboxDays`,
  `stage`. Checkbox to include.
- **Add assumptions to test** (from `implications` / `contradictions_unknowns`): each candidate is a
  row with an editable `statement`, a `category` select (defaulted from `research_type` →
  e.g. `pricing`→`pricing`, `customer_segment`→`customer`, `competitor`→`solution`), and a
  `risk_level` select. Checkbox to include each.
- **Record findings as (weak) evidence** (from `key_findings`): each is a row; **strength locked to
  1–2** with an inline note "Desk research is weak evidence (opinion-level). It will not raise your
  stage confidence." Checkbox to include each; optional link to one of the assumptions above.
- **Log a decision** (optional): if the report resolved a strategic choice, capture
  `decision`/`context`/`rationale`; `decision_type` is fixed to `research`.
- **Save proposed facts to memory** (from `proposed_memory_updates`): one checkbox per fact + a
  `fact_type` select. Header: "These become durable facts the AI remembers. You approve each."
- Footer: **"Apply selected"** → `POST …/apply` with only the checked items → success toast listing
  what was created and a link to the dashboard timeline; the report badge flips to **Applied**.
- **States:** nothing selected (apply disabled), partial-success/error per item surfaced clearly,
  "no action plans yet" guidance for the task path.

### 5.4 List — `/research`
Table of past reports (type, question, confidence, status, date), filter by type, link to each.
Empty state explains what research is for and links to `/research/new`.

---

## 6. AI / prompt design

**Model:** Claude **Sonnet** (`claude-sonnet-4-6`) — the foundation assigns the high-volume,
summarize/synthesize tier to Sonnet (§0.2), and the assignment confirms Sonnet is fine here.
(Diagnosis/review stay on Opus; research does not need Opus reasoning.)

**Pattern (reused verbatim from foundation §0.3):** retrieve → Claude with JSON-schema output via
tool use → validate with zod → persist. No raw model text is ever written to a persisted field.

**Inputs to the model** (rendered into the user message; full template in `prompt.md`):
- The chosen `research_type` and the founder's `research_question`.
- Startup profile (name, one-liner, business model, current stage, ICP, problem).
- Recent `memory_items` (durable facts already known).
- Retrieved `knowledge_cards` (operating principles to apply, not quote).

**Output schema:** `emit_research_report` tool, `input_schema` = the `properties` of
`research-report.schema.json` (the nine contract fields, `additionalProperties:false`). The model
**must** call the tool exactly once; free-text answers are rejected.

**System prompt:** see `steps/step8/prompt.md` (original language). It encodes the role, the
knowledge-only constraint, and the hard rules below.

**The MVP knowledge-source decision (model knowledge only vs. real web search) — DECIDED.**
> **MVP uses the model's own knowledge only. No web search, no browsing, no tools beyond the single
> output tool.** This is the simplest viable option: zero extra infra/keys/cost, deterministic
> latency, and — critically — it makes the honesty guardrail *enforceable*. Because there is no
> retrieval, the prompt forbids invented citations, every `source` is self-labeled
> `Model knowledge:`, and `confidence` is hard-capped at `medium`. A knowledge-only report is openly
> a *starting hypothesis*, which is exactly the right altitude for a founder who should be talking
> to customers, not reading desk research.
>
> **Upgrade path (post-MVP):** add `report_mode='web_search'` backed by a real search/browse tool
> (the deferred `WebSearch`/`WebFetch` tools, or an external search API). That mode gets a sibling
> system prompt that requires a real source per non-obvious finding and permits `confidence='high'`
> only when findings are multiply-sourced. `report_mode` and `model` columns already exist for this;
> knowledge-only remains a valid cheaper mode. See `prompt.md` change log.

**Guardrails (foundation §0.9 + assignment):**
1. **Never fabricate sources.** No invented URLs, citations, numbers, dates, company-as-fact, or
   quotes. Sources are self-labeled model knowledge; empty is acceptable and preferred over a fake.
   A deterministic post-check (§4.1 step 7) strips fabricated-looking entries.
2. **Mark confidence honestly.** Capped at `medium` in knowledge-only mode; server clamps `high`.
3. **Findings ≠ evidence.** Evidence created from a report is strength 1–2 only (§0). The prompt and
   the apply UI both enforce this so research can't inflate the evidence base.
4. **Be specific to this startup.** Implications/next action must reference the supplied founder
   context; generic output is a failure.
5. **Respect warning cards.** If a knowledge card warns against a premature move, don't recommend it
   just because the founder asked.
6. **Don't trust the model.** zod-validate the tool output; one bounded repair retry; then fail.

---

## 7. Acceptance criteria (definition of done)

A founder, signed in and owning a startup, can do all of the following, and only these behaviors are
accepted:

1. **Generate.** From `/research/new`, pick any of the six `research_type` values, ask a bounded
   question, and receive a persisted report whose JSON **passes the shared `ResearchReport` zod
   schema** (all nine fields present and well-typed).
2. **Contract conformance.** The stored row matches the contract exactly: `research_type` is one of
   the six enums; `key_findings`, `implications` are non-empty; `contradictions_unknowns` is
   non-empty; `confidence ∈ {low,medium}` (never `high` in MVP); `sources` entries (if any) are
   self-labeled `Model knowledge:`.
3. **No fabricated sources.** Across a 10-report manual spot-check, no entry contains a URL, a bare
   domain, a 4-digit year, or "et al." (i.e. the strip guardrail holds), and confidence is never
   `high`.
4. **Specific, not generic.** Implications and `recommended_next_action` reference the startup's
   stage/ICP/problem (manual review).
5. **View.** `/research/[id]` shows all nine fields with an honest confidence badge and the
   knowledge-only mode note.
6. **Feedback — task.** From the apply panel, approving the recommended action creates a `tasks` row
   under a chosen action plan with `status='todo'` and a matching `timeline_events` row.
7. **Feedback — assumption.** Approving an implication creates an `assumptions` row
   (`status='untested'`, founder-chosen category/risk).
8. **Feedback — evidence (capped).** Approving a finding as evidence creates an `evidence_items` row
   of `type='observation'` with `strength ≤ 2`; the server **rejects** any attempt to set
   `strength > 2` for research-sourced evidence.
9. **Feedback — decision.** Optionally logging a decision creates a `decisions` row with
   `decision_type='research'`.
10. **Feedback — memory (approval, not automatic).** `proposed_memory_updates` are **never** written
    automatically; only the items the founder checks become `memory_items` rows with
    `source='research'`, and the rest are discarded.
11. **Lifecycle.** Applying flips `research_reports.status` to `applied`; dismissing flips it to
    `dismissed`; both reflect in the UI.
12. **RLS.** A founder cannot read, generate against, or apply a report for another founder's
    `startup_id` (verified by attempting cross-tenant access → denied).

---

## 8. Test plan

### 8.1 Manual walkthrough (the definition-of-done slice)
1. Sign in as Founder A with a seeded startup profile (and ≥1 action plan from step6 so the task
   path is exercisable).
2. Generate one report of **each** of the six types. For each, confirm §7.1–§7.4 hold.
3. Open a report; confirm all nine fields render and the confidence badge is honest (§7.5).
4. Apply: create a task (pick an action plan), add 1 assumption, save 1 finding as evidence, log a
   decision, approve 1 of N memory updates. Confirm each row exists in its table, scoped to A, and a
   timeline event was written (§7.6–§7.11).
5. Try to set evidence `strength=5` via the API for a research-applied finding → expect rejection
   (§7.8).
6. As Founder B, attempt to `GET /api/research/[A's id]` and `POST …/apply` → expect denied (§7.12).
7. Confirm a not-applied report's `proposed_memory_updates` produced **zero** `memory_items` rows
   (§7.10 — approval, not automatic).

### 8.2 Automated tests
- **zod schema unit tests:** valid report passes; missing field, wrong enum, empty
  `contradictions_unknowns`, and `confidence='high'` all fail (the last is clamped, not stored).
- **Guardrail unit tests:** the source-strip function removes entries containing `http://`,
  `example.com`, `2023`, `et al.`; keeps `Model knowledge: …`. The confidence clamp turns `high` →
  `medium`. The evidence-strength validator rejects `strength=3`.
- **Apply mapping tests:** given a fixed report + a selection payload, assert the exact rows inserted
  into `tasks`/`assumptions`/`evidence_items`/`decisions`/`memory_items` (including forced
  `source='research'`, `decision_type='research'`, `strength≤2`) and the `status` transition.
- **RLS integration tests (Supabase):** cross-tenant SELECT/INSERT/UPDATE on `research_reports` and
  on the apply targets are denied.
- **LLM contract test (mocked + 1 live smoke):** mock the Anthropic client to return a fixed tool
  input and assert the full pipeline persists correctly; one live smoke test per CI nightly that a
  real Sonnet call returns schema-valid output for one prompt (kept out of the hot PR path for
  cost/flakiness).

### 8.3 Eval spot-check (lightweight, manual)
Run 5 fixed (startup, type, question) triples; a reviewer rates each report on: specific-to-startup
(y/n), no fabricated sources (y/n), confidence honest (y/n), next action drives real evidence (y/n).
Target: 5/5 on sources and confidence; ≥4/5 on specificity and next-action quality.

---

## 9. Risks & edge cases

- **Fabricated sources / hallucinated specifics** (top risk). Mitigation: knowledge-only mode +
  prompt hard rule + deterministic strip of citation-looking entries + manual spot-check in
  acceptance. Residual risk: a *plausible-sounding but wrong* general claim with no URL passes the
  filter — mitigated by the honest confidence cap and by framing reports as hypotheses in the UI.
- **Research inflating the evidence base** (false PMF). Mitigation: evidence from research capped at
  strength 1–2; UI labels it opinion-level; diagnosis (step4) already weights by strength.
- **Automatic memory writes** would violate the foundation. Mitigation: per-item approval; nothing
  in the apply path runs without a checked box.
- **Generic, low-value reports.** Mitigation: prompt anchors to founder context; acceptance checks
  specificity; the type picker forces a bounded question rather than "research my market".
- **Bias toward more desk research instead of customer contact.** Mitigation: prompt requires
  `recommended_next_action` to push toward real evidence; warning cards respected.
- **Model returns invalid JSON / breaks schema.** Mitigation: tool use + zod + one repair retry, then
  a clean `generation_failed` error (no partial persist).
- **Cost/latency abuse.** Mitigation: per-founder daily cap + in-flight debounce.
- **No action plan exists yet** (task can't be created). Mitigation: apply panel detects this and
  guides the founder to create a plan (step6) first; other apply paths still work.
- **`technical_feasibility` overreach** — model may opine on engineering it can't verify. Mitigation:
  confidence cap + contradictions_unknowns required + "starting hypothesis" framing.
- **Building this before the loop exists** (the deferral risk). Mitigation: this plan's top notice —
  schedule after step1–step7.

---

## 10. Effort & sub-task sequencing

Ordered checklist (assumes step1 done; ideally step3–step7 done per the deferral notice):

1. **Confirm step1 schema** includes `research_reports` with the three audit/lifecycle columns
   (`report_mode`, `model`, `status`) and its RLS policy; if not, file the migration delta (§11).
2. **Shared zod schemas** mirroring `research-report.schema.json` (output) + `GenerateResearchInput`
   + `ApplyResearchInput`; reuse the foundation's `Stage`/enum types.
3. **System prompt + tool definition** wired to the Anthropic client (Sonnet); render the user
   context template from DB rows.
4. **Generate Server Action** (`generateResearchReport`): auth → validate → rate-limit → retrieve →
   Claude → zod-validate (+ repair retry) → guardrail clamps → persist + timeline event.
5. **Read/list Route Handlers** (`GET /api/research`, `GET /api/research/[id]`).
6. **Request UI** (`/research/new`): type picker, question field, mode banner, loading/error/success.
7. **Report view** (`/research/[id]`): all nine fields + confidence badge + mode note + CTAs.
8. **Apply Route Handler** (`POST /api/research/[id]/apply`) with the §0 mapping, the evidence-
   strength cap, forced `source='research'`/`decision_type='research'`, timeline events, status flip;
   plus `dismiss`.
9. **Apply panel UI** (§5.3) — per-item approval for task/assumptions/evidence/decision/memory.
10. **List UI** (`/research`) + empty state.
11. **Guardrail unit tests, apply-mapping tests, RLS integration tests, mocked LLM pipeline test.**
12. **Manual end-to-end walkthrough** (§8.1) → acceptance sign-off.

---

## 11. Open questions / decisions to confirm

- **Schema delta to step1 (needs confirmation).** The contract's `ResearchReport` has only data
  fields. This step needs three audit/lifecycle columns on `research_reports` — `report_mode`,
  `model`, `status`. These are **additive** (not in the cross-step contract, not consumed elsewhere)
  and do not change any shared shape. **Proposed:** step1 adds them. If step1 prefers to keep the
  table minimal, `status`/`report_mode` could move to a small side table — but additive columns are
  simplest. *(Flagging per the rule against silently changing shared shapes — this only extends, it
  doesn't alter, the contract.)*
- **Task requires an `action_plan_id`.** `ActionPlanTask` has no nullable plan FK, so a research-
  derived task must attach to an existing plan. Confirm we want the "create a plan first" guidance
  (current choice) vs. allowing an "inbox"/unassigned task (would need a step1/step6 change — not
  proposed here).
- **Confidence cap policy.** MVP hard-caps knowledge-only confidence at `medium`. Confirm we never
  want `high` until web-search mode exists. (Recommended: yes, cap it.)
- **Decision type.** Research-derived decisions are forced to `decision_type='research'` (a value the
  contract already provides). Confirm we don't also want to let the founder pick `pivot`/`narrow`
  etc. from the same panel. (Recommended: keep `research`; other types belong in the weekly review,
  step7.)
- **Memory confidence mapping.** Approved memory facts inherit the report's `confidence`
  (low/medium). Confirm that mapping vs. always inserting research-sourced memory at `low`.
- **Out-of-contract research types** (SEO/content, legal/compliance, fundraising from the blueprint)
  are intentionally excluded because adding them changes the shared `ResearchType` enum. Confirm
  they stay out of the MVP (recommended) and are handled as a future contract revision if needed.
- **Web-search upgrade trigger.** Confirm the signal to build `report_mode='web_search'` (e.g.
  founders consistently rate knowledge-only reports as too generic). Until then, knowledge-only is
  the shipped mode.
