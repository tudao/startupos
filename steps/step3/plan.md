# Step 3 — Onboarding diagnosis (collect context + extract structured context)

> Conforms to `steps/step0-foundation/foundation.md` and `contracts.json`. Where this plan invents a
> shape not fixed by the foundation (notably the `structured_context` jsonb), it is **declared here as
> canonical** and step4 must consume it verbatim. Any deviation is flagged in §11.

---

## 1. Objective & scope

**Deliver** the first founder-facing experience: collect enough context to diagnose the startup's stage,
using the **11 canonical onboarding questions** (foundation 0.7). Persist **both** the raw answers and an
**AI-extracted structured context** into `onboarding_responses`, then hand off to the step4 diagnosis API.

In scope:
- The onboarding UI (screens, components, every state).
- Client + server validation (zod schemas shared per foundation 0.9).
- A **structured-context extraction** call (Claude **Sonnet** — high-volume/cheap tier) that converts the
  11 free-text answers into a typed `structured_context` object.
- Persistence into `onboarding_responses` (`raw_answers jsonb`, `structured_context jsonb`).
- **Seeding the accounts/subscriptions registry** from Question 9 ("tools and accounts") — staged for
  founder confirmation, not silently written (see §4.5).
- Handoff: after a successful save, trigger / enable the step4 diagnosis (`POST /api/diagnose`).

Explicitly **NOT** in scope:
- Computing the diagnosis itself (that is step4 — this step only assembles and persists context).
- Writing the actual `accounts` / `subscriptions` rows on the founder's behalf without confirmation
  (we stage candidates; the founder confirms in step5's registry UI or a confirmation modal).
- Editing/redacting memory, the dashboard, or the action plan (steps 5–7).
- Re-onboarding flows / multi-startup switching (one startup per founder for the MVP).

**Form vs. conversational — DECISION: a stepped (multi-step) form. Recommended.** Justification:

| Criterion | Stepped form (chosen) | Conversational chat |
|---|---|---|
| 11 **fixed** questions feeding a **deterministic** pipeline | Exact 1:1 mapping to `raw_answers` keys; no parsing of which question was answered | Must infer which of the 11 a free message addresses; brittle |
| Resume-later / partial save | Trivial (per-question persistence, deterministic progress) | Requires conversation-state reconstruction |
| Validation + "you skipped X" | Per-field, immediate | Awkward mid-conversation |
| Cost & latency | One Sonnet extraction call at the end | Many round-trips |
| Founder effort | Predictable, sees the finish line (progress bar) | Open-ended; higher drop-off risk |
| MVP build cost | Lowest | Higher (streaming, turn state, prompt-injection surface) |

The product's *value* is the diagnosis + loop, not a chat gimmick. A stepped form is the defensible MVP.
We keep the **conversational option open** for a later iteration by isolating the extraction call behind a
single function (`extractStructuredContext(rawAnswers)`) so the input source (form vs. chat transcript)
can change without touching step4. The form's tone/microcopy makes it feel like a "founder health check,"
not a dry survey (foundation/blueprint emotional layer).

---

## 2. Dependencies & unblocks

**Depends on (must exist first):**
- **step1** — schema, Auth, RLS. Specifically the tables: `startup_profiles`, `onboarding_responses`,
  `diagnosis_questions`, and (for Q9 seeding) `accounts` / `subscriptions`. Also `founders` + Supabase
  Auth session, and the RLS policies keyed on `auth.uid()`.
- **step0** — `DiagnosisResult`/`Assumption`/`KnowledgeCard` contracts (we only *produce input* for step4
  here, but the handshake shape matters).
- Env: `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY` (client, RLS-protected),
  `SUPABASE_SERVICE_ROLE_KEY` (server, extraction persistence), `ANTHROPIC_API_KEY` (server).

**Unblocks:**
- **step4** — the diagnosis API reads `onboarding_responses.structured_context` (and `raw_answers` as
  fallback context). This plan **defines the `structured_context` shape** step4 consumes (§4.4).
- **step5** — the SaaS setup checklist + account registry are pre-populated from Q9 candidates (§4.5).
- A `startup_profiles` row is created/updated from the first few answers (name, one_liner, icp, problem),
  giving the dashboard something to render.

**Parallel work to reconcile:** step1 (schema) and step2 (cards) are being planned in parallel; this plan
relies only on the foundation's canonical table shapes. The one cross-step shape this plan *originates* is
`structured_context` — see §4.4 and the §"Open questions" callout.

---

## 3. Database design

This step **touches** (does not define — step1 owns DDL) the following.

### 3.1 `onboarding_responses` (primary write target)
Foundation shape: `startup_id`, `raw_answers (jsonb)`, `structured_context (jsonb)`, `created_at`.
Step3 additions to request from step1 (flagged in §11):
- `id uuid pk default gen_random_uuid()`
- `status text` — `in_progress | submitted | extracted | failed` (drives resume-later + extraction state).
- `updated_at timestamptz` — for resume-later "last edited".
- `extraction_model text` and `extraction_error text` — provenance/debugging of the Sonnet call.
- A **uniqueness** expectation: at most one `in_progress`/active onboarding row per `startup_id` (the form
  upserts into a single draft row). Enforce with a partial unique index
  `unique (startup_id) where status in ('in_progress','submitted')`.

**RLS:** founder-owned via `startup_id`. Policy (foundation 0.4):
`USING (startup_id IN (SELECT id FROM startup_profiles WHERE founder_id = auth.uid()))`.
Client reads/writes the **draft** row with the anon key under RLS (autosave). The **extraction write**
(`structured_context`, `status='extracted'`) is performed server-side with the service role, after an
ownership check.

### 3.2 `startup_profiles` (upsert from early answers)
Created on onboarding start (or reused if present). Fields populated from answers:
`name` ← derived from Q1, `one_liner` ← Q1 condensed, `icp` ← Q2, `problem` ← Q3,
`business_model` default `saas`, `current_stage` left **null** until step4 writes it.

### 3.3 `diagnosis_questions` (read-only content)
The 11 questions are stored here as config/content (id, order, prompt, help_text, placeholder,
`maps_to` structured-context key, `min_len`/`max_len`, `seeds_registry bool` for Q9). The form renders
from this table so copy is editable without a deploy. Global read per foundation RLS.
(If step1 has not seeded this yet, the form falls back to the hardcoded 11 from foundation 0.7; flagged §11.)

### 3.4 `accounts` / `subscriptions` (Q9 candidates — staged, not auto-written)
We **populate**, never define (step1 owns the DDL). On extraction we produce *candidate* account rows from
Q9; see §4.5 for the field mapping and the confirm-before-write decision.

### 3.5 Indexes touched
- `onboarding_responses (startup_id)` (FK + RLS lookup).
- Partial unique index on `(startup_id) where status in ('in_progress','submitted')`.

---

## 4. API / server design

Three server entry points. All return the foundation's `{ data, error }` envelope (0.9). All validate input
and any LLM output with zod (0.2/0.9).

### 4.1 Autosave draft — `PATCH /api/onboarding/draft`
- **Method/Path:** `PATCH /api/onboarding/draft`
- **Auth:** Supabase session required; `startup_id` is **derived from the session** (never trusted from the
  client). If the founder has no `startup_profiles` row, create one first.
- **Purpose:** persist partial answers for resume-later. Debounced from the client (~800ms after typing
  stops, and on step change / blur).
- **Request JSON:**
  ```json
  {
    "answers": { "q1": "An AI ops cockpit for solo SaaS founders", "q2": "Solo technical SaaS founders pre-PMF" },
    "lastQuestionId": "q2"
  }
  ```
- **Validation (zod `DraftPatchSchema`):** `answers` is `Record<questionId, string>` where `questionId`
  matches `^q(1[01]|[1-9])$` (q1..q11); each value `string().max(4000)`; partial is allowed (draft).
- **Behavior:** upsert the single `in_progress` row for the founder's `startup_id`; merge `answers` into
  `raw_answers`; set `status='in_progress'`, bump `updated_at`. Mirror Q1/Q2/Q3 into `startup_profiles`.
- **Response:** `{ data: { onboardingId, updatedAt, savedKeys: ["q1","q2"] }, error: null }`.

> **Note:** Autosave can alternatively be done **directly from the client via Supabase under RLS** (no route
> needed) since it's a founder-owned write. We provide the route to keep `startup_profiles` mirroring and
> input normalization server-side and to centralize validation. Pick one in implementation (flagged §11).

### 4.2 Submit + extract — `POST /api/onboarding/submit`
- **Method/Path:** `POST /api/onboarding/submit`
- **Auth:** session required; `startup_id` derived from session; ownership re-verified before any write.
- **Purpose:** validate the **complete** answer set, run the Sonnet **structured-context extraction**, write
  `structured_context` + `status`, stage Q9 account candidates, and return enough for the client to proceed
  to diagnosis.
- **Request JSON:**
  ```json
  { "answers": { "q1": "...", "q2": "...", "...": "...", "q11": "..." }, "confirm": true }
  ```
- **Validation (zod `OnboardingSubmitSchema`):** all 11 keys **required**; each value
  `string().trim().min(<per-question min>).max(4000)`. Per-question minimums (also enforced client-side):
  q1,q2,q3 ≥ 12 chars; q4–q11 ≥ 8 chars; empty/whitespace rejected with a field-level error so the form can
  jump to the offending step.
- **Pipeline (server):**
  1. Load/lock the draft row for this `startup_id`; verify ownership.
  2. Merge submitted `answers` into `raw_answers`; set `status='submitted'`.
  3. Call `extractStructuredContext(rawAnswers)` → Claude Sonnet (see §6). Validate the model output with
     `StructuredContextSchema` (zod). On validation failure: one retry with a "your previous output failed
     validation: <zod issues>" repair message; on second failure set `status='failed'`, store
     `extraction_error`, and return a `partial` result (the diagnosis can still proceed using `raw_answers`).
  4. Persist `structured_context`, `extraction_model='claude-sonnet-4-6'`, `status='extracted'`,
     `updated_at=now()`. **Service-role** write, scoped to the verified `startup_id`.
  5. Build Q9 **account candidates** (§4.5) and return them (do **not** write `accounts` here unless the
     founder already opted in; default is stage + confirm).
- **Response JSON:**
  ```json
  {
    "data": {
      "onboardingId": "ob_...",
      "structuredContext": { "...": "see §4.4" },
      "accountCandidates": [
        { "vendor": "Vercel", "category": "hosting", "criticality": "high", "source": "q9", "confidence": "high" }
      ],
      "extraction": { "status": "extracted", "model": "claude-sonnet-4-6", "usage": { "input_tokens": 1100, "output_tokens": 480 } },
      "nextStep": "diagnose"
    },
    "error": null
  }
  ```
- **Error JSON (examples):**
  - 422 validation: `{ "data": null, "error": { "code": "validation_error", "fields": { "q6": "Please add at least a sentence." } } }`
  - 502 extraction (still recoverable): `{ "data": { "extraction": { "status": "failed" }, "nextStep": "diagnose" }, "error": { "code": "extraction_degraded", "message": "Structured extraction failed; diagnosis will use raw answers." } }`

### 4.3 Handoff to diagnosis
After a `2xx` from submit, the client calls step4's **`POST /api/diagnose`** (request body
`{ "startupId": "<derived server-side; client may omit>" }`). The diagnosis route re-derives `startup_id`
from the session and reads `onboarding_responses.structured_context` (falling back to `raw_answers` when
`status='failed'`). Step3 does **not** call the model that produces the diagnosis; it only guarantees the
context row exists and is the latest. Sequence:

```
[Form done] -> POST /api/onboarding/submit -> 200 {structuredContext, nextStep:"diagnose"}
            -> POST /api/diagnose            -> 200 {DiagnosisResult}   (step4)
            -> redirect /dashboard
```

### 4.4 `structured_context` — CANONICAL SHAPE (step4 consumes this verbatim)

This object is the **contract between the Sonnet extractor (step3) and the Opus diagnostician (step4)**.
It is intentionally evidence-oriented so the diagnosis prompt can reason against the foundation's
evidence-strength ladder (0.5) and stage gates. **Do not let step4 invent a different shape.**

```ts
// zod: StructuredContextSchema  (shared client/server; step4 imports the same schema)
interface StructuredContext {
  // --- Identity / framing (from q1–q3) ---
  product_summary: string;          // what they're building, 1–2 sentences (q1)
  target_customer: string;          // ICP in their words (q2)
  problem: string;                  // the problem being solved (q3)
  problem_urgency: string;          // why now (q4)

  // --- Progress & evidence (q5, q6) — the core of stage inference ---
  work_done: string[];             // discrete things done so far (q5), normalized to bullets
  evidence: Array<{
    claim: string;                  // what the founder says they have learned/seen
    type:                           // mapped to EvidenceItem.type vocabulary (contracts.json)
      | 'interview_note' | 'customer_quote' | 'metric' | 'campaign_result'
      | 'payment_signal' | 'prototype_feedback' | 'observation';
    strength: number;               // 1..9 estimate on the foundation ladder (0.5); extractor's best guess
    quantified: boolean;            // true if a number/cohort was given (e.g. "12 of 15 interviews")
  }>;

  // --- Goals & assets (q7, q8) ---
  goal_30_90_days: string;          // q7
  assets: string[];                // landing page, prototype, waitlist, docs… (q8)

  // --- Operating registry seed (q9) ---
  tools_accounts: Array<{
    vendor: string;                 // "Vercel", "Stripe", "GitHub"…
    category:                       // SaaS-plugin categories (blueprint §6 / handoff SaaS plugin)
      | 'domain' | 'email' | 'password_manager' | 'source_control' | 'hosting'
      | 'database' | 'auth' | 'billing' | 'analytics' | 'error_monitoring'
      | 'transactional_email' | 'support' | 'knowledge_base' | 'legal' | 'other';
    mentioned_plan?: string;        // if the founder named a tier
    raw_mention: string;            // the exact phrase, for traceability
  }>;

  // --- Risk & constraints (q10, q11) ---
  biggest_uncertainty: string;      // q10 — strong prior on the riskiest assumption
  constraints: string[];           // q11 — time, money, skills, regulatory…

  // --- Extractor self-assessment (helps the diagnosis calibrate confidence) ---
  signals: {
    has_paying_customers: boolean;       // any strength≥7 payment signal?
    has_retention_evidence: boolean;     // any strength≥8 retention/usage cohort?
    has_interview_evidence: boolean;     // any strength 4–5 interview pattern?
    builds_before_validation: boolean;   // warning: building product with no problem evidence
    overall_evidence_ceiling: number;    // max evidence.strength present (0 if none)
  };

  extraction_notes: string;         // free text: ambiguities, contradictions, what was missing
}
```

Rules for the extractor (enforced in §6 prompt and zod):
- `evidence` may be empty (`[]`) — that is itself a strong stage signal (likely `idea_verification`).
- `strength` MUST be on the 1..9 ladder; the extractor estimates conservatively (never inflates a
  compliment into a "payment signal"). Numeric bounds are enforced in **zod**, not in the JSON schema
  sent to the model (structured outputs cannot enforce `minimum`/`maximum` — see step4 §6 / §11).
- `signals` are **derived**, not invented — they must be consistent with `evidence[]`.

### 4.5 Q9 → accounts/subscriptions registry seeding

Question 9 ("What tools and accounts have you set up?") is the natural seed for the operating registry
(foundation 0.7 explicitly calls this out). Mapping from `structured_context.tools_accounts[]` to candidate
`accounts` rows (foundation 0.4 `accounts` columns):

| `tools_accounts[]` field | → `accounts` column | Derivation |
|---|---|---|
| `vendor` | `vendor` | direct |
| `category` | `category` | direct (already mapped to SaaS-plugin categories) |
| `mentioned_plan` | `plan` | if present |
| `raw_mention` | `notes` | "From onboarding Q9: '<raw_mention>'" |
| — | `criticality` | inferred from category (hosting/billing/auth/database/source_control = `high`; analytics/error_monitoring/transactional_email = `medium`; rest `low`) |
| — | `owner` | default to the founder's display name |
| — | `mfa_enabled` | `null` (unknown; surfaced as a checklist gap in step5) |
| — | `monthly_cost`,`renewal_date`,`admin_url`,`login_method` | `null` (founder fills later) |

**Write policy — stage + confirm (DECISION):** the submit response returns `accountCandidates`. We do
**not** insert `accounts` rows automatically, because Q9 free text is lossy (founders write "the usual
stack"). The founder confirms in a lightweight modal at the end of onboarding **or** later in step5's
registry. On confirm, the client (or a small `POST /api/accounts/seed` owned by step5) inserts the
confirmed candidates. This keeps the registry trustworthy and avoids junk rows. `subscriptions` are **not**
seeded here (no billing-cadence/amount data in Q9) — they're created in step5. Flagged for step5 §11.

---

## 5. UI design

Route: `/onboarding` (App Router, authenticated). A single stepped wizard component
`<OnboardingWizard/>` rendering one question per step (or grouped 2–3 per step to reduce perceived length —
default: **one per step** with an optional "show all" mode). Built with Tailwind + the lean component set.

### 5.1 Screens / components
- **`OnboardingIntro`** — one-screen framing: "Let's do a quick founder health check (about 5 minutes).
  Be honest about evidence — that's what makes the diagnosis useful." CTA: *Start*. Shows a
  resume banner if a draft exists ("Pick up where you left off — last edited 2h ago").
- **`OnboardingWizard`** — the stepper. Sub-components:
  - `ProgressBar` (`Question 5 of 11`, percent complete from answered count).
  - `QuestionCard` — label (from `diagnosis_questions.prompt`), help text/placeholder, a `<textarea>`
    (autosize), live char counter, and per-question hints (e.g. Q6: "What proof — interviews, sign-ups,
    payments? Numbers help."; Q9: "List tools/accounts — domain, hosting, billing, analytics, etc.").
  - `NavControls` — *Back* / *Next* / (final step) *See my diagnosis*.
  - `SaveStatus` — "Saved" / "Saving…" / "Couldn't save — retrying" indicator tied to autosave.
- **`Q9HelperChips`** (optional nicety) — quick-add chips for common SaaS tools (Vercel, Supabase,
  Stripe, GitHub, PostHog, Sentry, Resend, Google Workspace, 1Password) that append to the Q9 textarea —
  improves extraction quality with near-zero cost.
- **`ExtractionPending`** — shown after submit while the Sonnet call runs ("Reading your answers…",
  ~1–3s). Skeleton, not a blocking spinner.
- **`AccountConfirmModal`** — lists `accountCandidates` with checkboxes + editable vendor/category;
  *Add to my registry* / *Skip for now*. (Calls step5's seed endpoint on confirm.)
- **`DiagnosisHandoff`** — "Diagnosing your stage…" while `POST /api/diagnose` runs (step4 owns the
  result UI; this is just the transition state), then redirect to `/dashboard`.

### 5.2 Every state (empty / in-progress / validation error / saving / done / resume-later)
| State | Trigger | UI |
|---|---|---|
| **Empty** | No draft, first visit | `OnboardingIntro` + *Start*; wizard shows Q1 with empty textarea + placeholder. |
| **In-progress** | Some answers entered | ProgressBar advances; *Next* enabled when current field meets min length. |
| **Validation error** | *Next*/submit with too-short/empty field | Inline field error ("Please add at least a sentence."), field focused, *Next* disabled until fixed; on submit, jump to the first invalid step. |
| **Saving** | Autosave in flight | `SaveStatus` = "Saving…"; on success "Saved ✓"; on failure "Couldn't save — retrying" + silent retry (3×, backoff). Local copy retained so nothing is lost. |
| **Submitting / extracting** | Final *See my diagnosis* | `ExtractionPending` skeleton; buttons disabled; cannot double-submit (idempotent on the draft row). |
| **Extraction degraded** | Sonnet failed twice | Non-blocking toast: "We couldn't fully analyze your answers, but we can still diagnose from them." Proceed to diagnosis using `raw_answers`. |
| **Done** | Submit 200 | `AccountConfirmModal` (if candidates) → `DiagnosisHandoff` → redirect `/dashboard`. |
| **Resume-later** | Return visit with `status='in_progress'` | Resume banner; wizard hydrated from `raw_answers`; lands on `lastQuestionId`. |

### 5.3 Flow (happy path)
`/onboarding` → Intro → Q1…Q11 (autosave each) → *See my diagnosis* → `ExtractionPending`
→ `AccountConfirmModal` → `DiagnosisHandoff` → `/dashboard`.

### 5.4 Accessibility / UX guardrails
Labels tied to inputs; error text announced (aria-live); keyboard nav (Enter on a single-line hint /
Cmd+Enter to advance); no destructive auto-actions; the founder can always go *Back* and edit before submit.

---

## 6. AI / prompt design (structured-context extraction)

This is the **only** model call in step3. It is the high-volume/cheap tier per foundation 0.2.

- **Model:** **Claude Sonnet** — `claude-sonnet-4-6` (foundation 0.2: summarize/extract tier; cheaper/faster
  than Opus). Pricing $3 / $15 per MTok in/out.
- **Why Sonnet, not Opus:** extraction is structural (map free text → typed fields), not the
  quality-critical reasoning that the *diagnosis* requires. Reserve Opus (step4) for the actual judgment.
- **Call config:**
  - `thinking: { type: "adaptive" }` (4.6 supports adaptive; light task — it will think little).
  - **Structured output** via `output_config.format` (json_schema) **and** server-side zod validation
    (`StructuredContextSchema`). Never trust raw text (foundation 0.2).
  - `max_tokens: 1500` (the object is small; well under any timeout — non-streaming is fine).
  - Prompt-cache the **static system prompt + the question definitions** with `cache_control: ephemeral`
    (they're identical across founders); only the 11 answers vary per request. ~90% read discount on the
    cached prefix.
- **System prompt (sketch — original language, English):**
  > "You are an information-extraction step in a startup diagnosis system. You convert a founder's 11
  > free-text onboarding answers into a strict JSON object. You do **not** diagnose, advise, or flatter.
  > Be conservative about evidence: a compliment is not a payment signal; an opinion is not a behavioral
  > signal. Use the 1–9 evidence-strength ladder: 1 opinion, 2 founder intuition, 3 anecdote, 4 interview
  > pattern, 5 behavioral signal, 6 prototype commitment, 7 payment/signed intent, 8 retention/usage
  > cohort, 9 repeatable economics. If something was not stated, leave the field empty/false — never
  > invent. Map any tools/accounts the founder mentions to the provided category list. Output **only** the
  > JSON object matching the schema."
- **Input injection:** the 11 answers are passed as a labeled block in the user turn:
  ```
  Q1 (What are you building?): <q1>
  Q2 (Who is the target customer?): <q2>
  ...
  Q11 (What constraints do you have?): <q11>
  ```
- **Output schema:** matches `StructuredContext` (§4.4). **Numeric bounds (`strength` 1..9,
  `overall_evidence_ceiling`) are NOT expressed in the json_schema** (structured outputs strip
  `minimum`/`maximum`); they are enforced in zod after the call, and clamped if slightly off.
- **Guardrails for the extractor:**
  - Never escalate certainty: when evidence is vague, prefer lower `strength` and set `quantified=false`.
  - `signals.builds_before_validation = true` only when `work_done` shows product-building **and**
    `evidence[]` has nothing at strength ≥4.
  - `signals` must be derivable from `evidence[]` (post-validation cross-check; on mismatch, recompute
    `signals` deterministically from `evidence[]` server-side rather than trusting the model).
- **Failure handling:** see §4.2 pipeline step 3 (one repair retry, then degrade to `raw_answers`).

> IP note: the extraction prompt and any category/ladder wording are **original** (foundation 0.9). No
> third-party book content is reproduced.

---

## 7. Acceptance criteria

1. A founder can complete all 11 questions and submit; `onboarding_responses` has a row with
   `raw_answers` (all 11 keys) and `structured_context` populated, `status='extracted'`.
2. `structured_context` validates against `StructuredContextSchema` and matches §4.4 exactly (the shape
   step4 imports).
3. Partial progress survives a refresh / logout (resume-later restores answers and lands on the last
   question).
4. Client + server both reject an empty or too-short required answer with a field-level error; the form
   jumps to the offending question on submit.
5. The extraction call uses `claude-sonnet-4-6`, returns structured output, and is validated by zod; a
   forced model-validation failure triggers exactly one repair retry, then a graceful degrade (status
   `failed`, diagnosis still reachable via `raw_answers`).
6. Q9 answers produce `accountCandidates` with correct vendor/category mapping; no `accounts` rows are
   written without explicit founder confirmation.
7. `startup_id` is always derived/verified from the authenticated session; a request with a forged/foreign
   `startup_id` is rejected (RLS + ownership check).
8. On success the client transitions to `POST /api/diagnose` (step4) and then `/dashboard`.
9. The static prompt prefix is cached (`usage.cache_read_input_tokens > 0` on the 2nd+ extraction).

---

## 8. Test plan

**Manual walkthrough (definition of done, foundation 0.9):**
- Sign in (magic link), go to `/onboarding`, answer all 11 with a *clearly early-stage* startup (no
  evidence) → expect `evidence: []`, `signals.overall_evidence_ceiling: 0`. Then repeat with a *PMF-ish*
  startup ("420 paying users, 6-month cohort retains 78%") → expect a `metric`/`payment_signal` at
  strength 7–8 and `has_retention_evidence: true`.
- Refresh mid-form; confirm resume.
- Submit with Q6 blank → field error + jump to Q6.
- Inspect the persisted row in Supabase; confirm both jsonb columns.
- Confirm Q9 ("Vercel, Supabase, Stripe, GitHub") → 4 candidates with categories hosting/database/billing/
  source_control; confirm modal; verify nothing written until confirm.

**Automated:**
- **Unit (zod):** `DraftPatchSchema`, `OnboardingSubmitSchema`, `StructuredContextSchema` accept valid and
  reject invalid (missing keys, short answers, out-of-range `strength`).
- **Unit (mapping):** `tools_accounts[] → accountCandidates[]` category/criticality derivation.
- **Unit (signals):** deterministic `signals` recompute from a fixed `evidence[]` fixture.
- **Integration (mocked Anthropic):** submit pipeline with a stubbed Sonnet response → persists
  `structured_context`; stub an invalid response → one retry → degrade path sets `status='failed'`.
- **Integration (RLS):** founder A cannot read/patch founder B's `onboarding_responses` (service-role
  write still scoped by verified `startup_id`).
- **E2E (Playwright):** intro → 11 steps → submit → handoff stub → `/dashboard`; resume-later; validation
  jump.
- **(Optional) Eval harness:** 8–10 hand-labeled founder profiles with expected `signals`/`evidence` and an
  assertion that the extractor's `overall_evidence_ceiling` is within ±1 of the label (catches inflation).

---

## 9. Risks & edge cases

- **Extraction inflation** (turning compliments into payment signals) → conservative prompt + zod clamp +
  deterministic `signals` recompute + eval harness. This is the highest-leverage risk because step4's
  confidence depends on it.
- **Lossy Q9 ("the usual stack")** → stage + confirm; never auto-write `accounts`.
- **Sonnet downtime / 429 / timeout** → SDK auto-retry + one repair retry + degrade to `raw_answers` so the
  founder is never blocked from a diagnosis.
- **Double-submit / racing autosave** → single draft row keyed by `startup_id`; submit is idempotent
  (re-running re-extracts and overwrites).
- **Founder writes a novel** (4k+ chars) → cap at 4000 chars/field (validation) to bound tokens/cost.
- **No `diagnosis_questions` seed yet** → fall back to hardcoded 11 (foundation 0.7).
- **PII in answers** → answers are founder-owned, RLS-protected; do not log full answers server-side (log
  ids + token counts only). Don't store secrets; Q9 is tool *names*, not credentials.
- **Prompt-cache miss** (silent) → keep the system prompt byte-stable (no timestamps/UUIDs in the prefix);
  verify `cache_read_input_tokens` in tests.
- **Schema drift between step3 and step4** → `StructuredContextSchema` lives in one shared module imported
  by both routes (single source of truth).

---

## 10. Effort & sub-task sequencing

1. Confirm step1 has `onboarding_responses` (+ status/updated_at columns) and `diagnosis_questions`; if not,
   request the columns in §3 (or proceed with hardcoded questions).
2. Author shared zod schemas: `DraftPatchSchema`, `OnboardingSubmitSchema`, **`StructuredContextSchema`**
   (export from a shared module; step4 imports it).
3. Build `extractStructuredContext(rawAnswers)`: Anthropic Sonnet call, json_schema output, cache_control on
   the static prefix, zod validation + one repair retry + deterministic `signals` recompute.
4. Implement `PATCH /api/onboarding/draft` (or client-RLS autosave) with `startup_profiles` mirroring.
5. Implement `POST /api/onboarding/submit` (validate → extract → persist → stage Q9 candidates → respond).
6. Build the UI: `OnboardingIntro`, `OnboardingWizard` (+ ProgressBar/QuestionCard/NavControls/SaveStatus),
   `ExtractionPending`, `AccountConfirmModal`, `DiagnosisHandoff`; wire autosave + resume.
7. Wire the handoff: on submit success → `POST /api/diagnose` → `/dashboard`.
8. Tests (§8): zod units, mapping/signals units, mocked-Anthropic integration, RLS, E2E, optional eval.
9. Microcopy pass (founder-health-check tone) + accessibility pass.

---

## 11. Open questions / decisions to confirm

- **[Cross-step, blocking for step4] `structured_context` shape (§4.4)** is **defined here as canonical**.
  Step4 must import `StructuredContextSchema` and read these exact fields. If step4 needs additional fields,
  add them here — do not fork the shape. **Reconcile with the parallel step4 plan.**
- **[Step1] Columns to add to `onboarding_responses`:** `status`, `updated_at`, `extraction_model`,
  `extraction_error`, and the partial unique index on `(startup_id) where status in ('in_progress',
  'submitted')`. Confirm step1 includes these.
- **[Step1] `diagnosis_questions` seed:** confirm the 11 questions (with `maps_to`, `seeds_registry`,
  min-length) are seeded; otherwise the form uses the hardcoded foundation 0.7 list.
- **[Step5] Account seeding endpoint:** who owns `POST /api/accounts/seed` (insert confirmed candidates)?
  Proposed: step5 (registry UI). Step3 only returns candidates. Confirm ownership; confirm `subscriptions`
  are out of scope for onboarding.
- **Autosave transport:** route (`PATCH /api/onboarding/draft`) vs. direct client RLS write. Recommend the
  route for centralized validation + `startup_profiles` mirroring; confirm.
- **Question grouping:** one-question-per-step (recommended, lower perceived effort risk via progress bar)
  vs. grouped pages. Confirm with a quick UX check.
- **Confirm-before-write for accounts:** confirmed as **stage + confirm**. If product wants
  auto-seed-then-edit instead, change §4.5 (and note the junk-row risk).
