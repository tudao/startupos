# Step 6 — Action Plan Generator

> Conforms to `step0-foundation/foundation.md` and `step0-foundation/contracts.json`. Where this step
> needs a shape, enum, or column that the foundation does not yet pin down, it is flagged in
> **§11 Open questions / decisions to confirm** rather than silently invented.

This step is the **hinge of the loop**. It turns a `DiagnosisResult` (current stage + riskiest
assumption) into a concrete, timeboxed `action_plan` + `tasks`, links them to the open `loop_cycle`,
and lets the founder accept/edit before the plan goes active. Steps 5 and 7 quote the same lifecycle.

---

## Canonical loop-cycle state machine (stated verbatim in steps 5, 6, 7)

```
[step4] Diagnosis produced
    └─ insert diagnoses
    └─ write riskiest_assumption -> assumptions  (risk_level='high', status='untested')
    └─ OPEN loop_cycles  { status:'active', diagnosis_id:set, action_plan_id:null, opened_at:now }
            │
[step6] Action plan generated  (auto on diagnosis, as a DRAFT)
    └─ insert action_plans  { status:'draft', riskiest_assumption_id:set }
    └─ insert tasks[]        { status:'todo' }
    └─ LINK: set loop_cycles.action_plan_id = action_plans.id   ← FK lives on loop_cycles
    └─ founder reviews -> Accept => action_plans.status='active'
            │
[step7] Founder executes -> captures evidence_items (linked to startup, optional assumption)
            │
[step7] Weekly review closes the loop
    └─ insert weekly_reviews
    └─ promote decision -> decisions row
    └─ update assumptions (strengthened/weakened/status)
    └─ update startup_profiles.current_stage (if it moved)
    └─ CLOSE the active loop_cycle { status:'closed', closed_at:now }
            │
    └─ TRIGGER re-diagnosis (step4 re-runnable pipeline)
            └─ OPENS the next loop_cycle  ──►  back to [step6] for the next plan
```

**Three load-bearing facts that all three steps must honor:**
1. The plan↔cycle link is `loop_cycles.action_plan_id` (FK on `loop_cycles`). There is **no**
   `loop_cycle_id` column on `action_plans`. Do not add one.
2. A startup has **at most one `loop_cycles` row with `status='active'`** at a time. "The current loop"
   means that row.
3. `action_plans.status` and `loop_cycles.status` enums are **not** in `contracts.json`. They are
   defined here for behavior and owned by step1's DDL (see §3 and §11).

---

## 1. Objective & scope

### Objective
Given the current `DiagnosisResult` for a startup, generate **one** stage-appropriate action plan whose
tasks each test the **riskiest assumption** (or an adjacent stage-gating assumption), then persist it and
wire it into the open loop cycle so the dashboard (step5) can render it and the founder can execute it
(step7).

### In scope
- **Trigger:** auto-generate a **draft** plan immediately after a diagnosis is written (default), plus a
  manual "Generate / Regenerate plan" action.
- **Generation pipeline** reusing the foundation pattern: retrieve `action_template` (+ supporting) cards
  → call Claude (**Opus**, `claude-opus-4-8`) with JSON-schema/tool-use output → zod-validate → persist.
- **Persistence:** insert one `action_plans` row + N `tasks` rows; set `loop_cycles.action_plan_id`;
  resolve `assumption_tested` to `assumptions.id` where possible.
- **UI:** view the generated plan, accept the whole plan, edit/remove individual tasks, add a task,
  re-generate. Accept flips `action_plans.status` `draft → active`.
- **Deliverables:** this `plan.md`, `action-plan.schema.json` (generated-output schema), `prompt.md`
  (the generator system prompt, original language).

### Explicitly NOT in scope
- The diagnosis itself (step4). Step6 **consumes** the `DiagnosisResult` + the open `loop_cycle`.
- Evidence capture and weekly review (step7).
- Task scheduling, calendar/reminders, notifications, recurring tasks.
- Multi-plan concurrency: exactly one active plan per active loop cycle.
- Generating SaaS-ops setup tasks — those live in the step5 SaaS checklist, not in the assumption-testing
  action plan. (The plan **may** reference an ops gap in `why_it_matters`, but tasks here are
  validation/experiment tasks, not "set up Stripe".)

---

## 2. Dependencies & unblocks

### Requires (must exist first)
- **step1** — tables `action_plans`, `tasks`, `loop_cycles`, `assumptions`, `diagnoses`,
  `startup_profiles`, `knowledge_cards`, `timeline_events`; RLS policies; the `Stage`/`TaskStatus` enums.
- **step2** — seeded `knowledge_cards`, specifically `card_type='action_template'` cards (≥5, one family
  per stage) plus `stage_gate` / `warning_rule` cards for guardrails.
- **step4** — produces the `DiagnosisResult` row, the high-risk `assumptions` row, and **opens the
  `loop_cycle`** (`status='active'`, `action_plan_id=null`). See the §11 seam note: step4 is planned in
  parallel; this plan assumes step4 opens the cycle and step6 only links into it.
- Foundation env: `ANTHROPIC_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY` (server-only).

### Unblocks
- **step5** — dashboard "Current action plan" section reads the active plan + tasks.
- **step7** — tasks are the unit the founder executes against; `evidence_to_collect[]` seeds the evidence
  capture form; the weekly review closes the cycle and re-triggers this generator for the next loop.

---

## 3. Database design

No new tables. This step **writes** the following (DDL owned by step1; shapes from the foundation).

### `action_plans` (insert + status update)
Foundation inventory: `id`, `startup_id`, `stage`, `riskiest_assumption_id`, `summary`, `status`,
`created_at`.

| Column | Written by step6 | Notes |
|---|---|---|
| `id` | server (uuid default) | |
| `startup_id` | server | from the authenticated founder's startup (ownership-checked) |
| `stage` | from `DiagnosisResult.current_stage` | `Stage` enum |
| `riskiest_assumption_id` | FK → `assumptions.id` | the high-risk assumption from this diagnosis |
| `summary` | from LLM `plan_summary` | one-paragraph framing of the plan |
| `status` | `'draft'` on insert → `'active'` on accept | **enum defined here**, see below |
| `created_at` | server | |

**`action_plans.status` enum (proposed; step1 owns the DDL):**
`'draft' | 'active' | 'completed' | 'archived'`
- `draft` — generated, awaiting founder accept.
- `active` — accepted; the live plan for the open loop cycle.
- `completed` — superseded when the loop closes (weekly review) and a new cycle/plan begins.
- `archived` — discarded draft (e.g. founder regenerated before accepting).

### `tasks` (insert) — one row per generated task, matching the `ActionPlanTask` contract
Contract fields: `id`, `action_plan_id`, `title`, `why_it_matters`, `stage`, `assumption_tested`,
`success_criteria`, `evidence_to_collect[]`, `timebox_days`, `status`.

| Column | Source | Notes |
|---|---|---|
| `id` | server | |
| `action_plan_id` | FK → the new `action_plans.id` | |
| `title` | LLM | |
| `why_it_matters` | LLM | |
| `stage` | LLM (validated == plan stage) | reject if a task targets a different stage (§9) |
| `assumption_tested` | LLM text → resolved to `assumptions.id` when it matches; else stored as text | see §4 resolution step |
| `success_criteria` | LLM | quantified where possible |
| `evidence_to_collect` | LLM `string[]` | feeds step7 evidence form |
| `timebox_days` | LLM (int, clamped 1–30) | |
| `status` | server default `'todo'` | `TaskStatus` enum; **never from the LLM** |

> **Generated-shape → contract mapping (so the schema does not read as a divergence):** the LLM emits
> only the *content* fields of `ActionPlanTask` (`title`, `why_it_matters`, `stage`, `assumption_tested`,
> `success_criteria`, `evidence_to_collect[]`, `timebox_days`). The server assigns `id` and
> `action_plan_id` and defaults `status='todo'` on persist. See `action-plan.schema.json`.

### `loop_cycles` (update only)
Inventory: `id`, `startup_id`, `diagnosis_id`, `action_plan_id`, `status`, `opened_at`, `closed_at`.
Step6 sets `action_plan_id` on the **active** cycle for this startup. **`loop_cycles.status` enum
(proposed; step1 owns DDL):** `'active' | 'closed'`.

### `timeline_events` (append)
Insert `{ event_type:'action_plan_generated', payload:{ action_plan_id, stage, task_count, model } }`
on persist, and `{ event_type:'action_plan_accepted', payload:{ action_plan_id } }` on accept.

### `assumptions` (read; possible status nudge)
Read the high-risk assumption to anchor the prompt. When the plan is accepted, optionally set that
assumption's `status` `untested → testing` (it now has an active test plan). Flagged in §11.

### RLS / access
All step6 writes happen **server-side with the service-role key**, but every write is scoped to the
authenticated founder's `startup_id`, resolved from `auth.uid()` → `startup_profiles` (never trust a
client-supplied `startup_id`). Reads of `knowledge_cards` are global/read-only per foundation §0.4.

### Indexes assumed (created by step1, used here)
- `action_plans(startup_id, status)` — fetch the active plan fast.
- `tasks(action_plan_id)` — fetch a plan's tasks.
- `loop_cycles(startup_id, status)` — find the active cycle.

---

## 4. API / server design

Two surfaces: a **Server Action** for the UI mutations (accept/edit/regenerate) and a **Route Handler**
that runs the AI generation pipeline (so it can also be called by step4's post-diagnosis hook).

### 4.1 Generation pipeline — `POST /api/action-plan/generate`

Used both by the **auto-trigger** (called by step4 right after a diagnosis persists) and by the manual
"Generate plan" button.

**Request** (zod-validated):
```ts
{
  startupId: string;          // verified against auth.uid() server-side
  diagnosisId: string;        // the DiagnosisResult to plan from
  mode?: 'auto' | 'manual';   // default 'manual'; affects timeline copy only
  regenerate?: boolean;       // if true, archive the current draft first
}
```

**Response** (`{ data, error }` per foundation §0.9):
```ts
// 200
{ data: { actionPlan: ActionPlan, tasks: ActionPlanTask[] }, error: null }
// 4xx/5xx
{ data: null, error: { code: string, message: string } }
```

**Pipeline (server, service role):**
1. **AuthZ** — resolve `auth.uid()` → `startup_profiles`; assert the `startupId` belongs to the founder.
   Reject otherwise (`error.code='forbidden'`).
2. **Load context** — fetch the `diagnoses` row (must belong to the startup), the linked high-risk
   `assumptions` row, the `startup_profiles` row, and a compact recent-evidence summary (latest 5
   `evidence_items` for this startup, for grounding).
3. **Guard: open cycle** — find the `loop_cycles` row with `status='active'` for this startup. If none,
   it is the step4 seam failing — return `error.code='no_open_cycle'` (the UI surfaces "Run a diagnosis
   first"). If `regenerate`, set the existing draft `action_plans.status='archived'` and null its link.
4. **Retrieve cards** — `SELECT * FROM knowledge_cards WHERE card_type IN
   ('action_template','stage_gate','warning_rule','interview_rule') AND (stage = $stage OR stage IS NULL)`.
   No vector search at ~50 cards (foundation §0.3). Cap at ~20 cards; prefer `action_template` for the
   diagnosed stage, then global guardrail cards.
5. **Call Claude (Opus, `claude-opus-4-8`)** — system prompt = `prompt.md`; user content = the
   structured founder context + diagnosis + the retrieved cards; request structured output via tool use
   constrained to `action-plan.schema.json`. Temperature low (~0.3). One retry on malformed output with
   an explicit "return only valid JSON for the schema" repair message; on second failure return
   `error.code='generation_failed'`.
6. **Validate (zod)** — parse against the zod mirror of `action-plan.schema.json`. Enforce: 3–6 tasks;
   every `task.stage === diagnosis.current_stage`; `timebox_days` integer 1–30; non-empty
   `evidence_to_collect`; `success_criteria` present. **Deterministic guardrail post-check** (foundation
   §0.3/§0.9): if `current_stage ∈ {idea_verification, customer_problem_fit}` and any task title/why
   implies "build the product / billing / scale ads", reject that task or fail with a guardrail message.
7. **Resolve assumptions** — for each task, if `assumption_tested` text closely matches the high-risk
   assumption `statement`, replace it with that `assumptions.id`; otherwise keep the text. Set the plan's
   `riskiest_assumption_id` to the high-risk assumption id.
8. **Persist (transaction):** insert `action_plans` (`status='draft'`) → insert `tasks`
   (`status='todo'`) → `UPDATE loop_cycles SET action_plan_id=$planId WHERE id=$activeCycleId` → insert
   `timeline_events` (`action_plan_generated`). Roll back all on any failure.
9. **Return** the plan + tasks.

### 4.2 Server Action — plan review mutations

A single server action module (`app/actions/action-plan.ts`) exposing:

```ts
acceptActionPlan(planId: string): Promise<{ data: ActionPlan|null, error }>
// guard: plan belongs to founder & status==='draft'
// => UPDATE action_plans SET status='active'; optionally assumptions.status='testing';
//    insert timeline_events('action_plan_accepted'); revalidate dashboard.

updateTask(taskId: string, patch: Partial<EditableTaskFields>): Promise<...>
// EditableTaskFields = { title, why_it_matters, success_criteria, evidence_to_collect, timebox_days }
// stage & status are NOT founder-editable here (stage is gated; status is owned by step7 execution).

deleteTask(taskId: string): Promise<...>          // guard: >=1 task must remain on the plan
addTask(planId: string, task: NewTaskInput): Promise<...>
// NewTaskInput mirrors EditableTaskFields + assumption_tested; server sets stage=plan.stage, status='todo'.

regenerateActionPlan(startupId, diagnosisId): Promise<...>
// thin wrapper that calls POST /api/action-plan/generate with regenerate:true.
```

All actions: re-check ownership via `auth.uid()`, return `{ data, error }`, and `revalidatePath` the
dashboard + plan routes.

### Error codes (stable)
`forbidden` · `no_open_cycle` · `diagnosis_not_found` · `no_action_templates` · `generation_failed` ·
`validation_failed` · `guardrail_violation` · `last_task` (delete blocked) · `not_draft` (accept on a
non-draft plan).

---

## 5. UI design

### Routes / placement
- **Inline on the dashboard** (step5 "Current action plan" card) — shows the active plan's tasks
  (read-mostly, with status toggles handled in step7).
- **Dedicated review screen** `app/(app)/plan/page.tsx` — used for the **draft accept/edit** flow and
  regeneration. Auto-trigger lands the founder here right after diagnosis (or surfaces a dashboard
  banner "Your action plan is ready — review it").

### Component tree (review screen)
```
<PlanReviewPage>
  <PlanHeader>                      // stage chip, "Plan for: <riskiest assumption>", status badge
  <PlanSummaryCard>                 // action_plans.summary (the LLM framing)
  <TaskList>
    <TaskCard> × N                  // one per task
      ├─ <TaskTitle> (editable)
      ├─ <WhyItMatters> (editable)
      ├─ <AssumptionTestedTag>      // links to the assumption (chip)
      ├─ <SuccessCriteria> (editable)
      ├─ <EvidenceToCollectList> (editable chips)
      ├─ <TimeboxBadge> (editable, days)
      └─ <TaskRowActions> (Edit / Delete)
  <AddTaskButton>
  <PlanActions>
      ├─ <AcceptPlanButton>         // primary CTA: draft -> active
      ├─ <RegeneratePlanButton>     // secondary; confirms (archives current draft)
      └─ <BackToDashboardLink>
  <GuardrailNote>                   // renders any "what not to do yet" carried from the diagnosis
```

### UI states (every section)
| State | Trigger | What the founder sees |
|---|---|---|
| **No diagnosis / no open cycle** | `no_open_cycle` | Empty state: "Run your diagnosis to get an action plan." CTA → onboarding/diagnosis (step3/4). |
| **Generating** | pipeline in flight (auto or manual) | Skeleton task cards + "Building your plan from your diagnosis…" with a cancel-safe spinner. Typical latency 5–20s (Opus); show a reassuring sub-line. |
| **Draft ready** | plan persisted, `status='draft'` | Editable task cards + **Accept plan** primary CTA + Regenerate. Banner: "Review and accept — you can edit any task." |
| **Active** | `status='active'` | Read-mostly task cards with status controls (owned by step7); Accept replaced by "Plan active — go capture evidence" CTA → step7. |
| **Edit (per task)** | Edit on a `TaskCard` | Inline form (fields per `EditableTaskFields`); Save/Cancel; optimistic update + rollback on error. |
| **Generation failed** | `generation_failed` / `validation_failed` / `guardrail_violation` | Error card with the reason and a **Try again** button; never persists a partial plan. |
| **Empty templates** | `no_action_templates` | Admin-facing error: "No action templates seeded for this stage." (links to step2). |

### Responsive notes
- **Desktop (≥1024px):** task cards in a single readable column (max-width ~760px) so long
  `why_it_matters`/`success_criteria` stay legible; plan actions sticky at the bottom.
- **Tablet:** same single column; `EvidenceToCollect` chips wrap.
- **Mobile (<640px):** full-width cards; `PlanActions` becomes a sticky bottom bar with Accept primary;
  per-task Edit opens a full-screen sheet rather than inline.

### Primary call-to-action
**Accept plan** (draft → active). After accepting, the CTA on the dashboard and plan screen becomes
**"Capture evidence"** → step7, which is how the founder advances the loop.

---

## 6. AI / prompt design

- **Model:** Claude **Opus** (`claude-opus-4-8`) — quality-critical, low volume (foundation §0.2).
  Confirm the exact model id at build time.
- **System prompt:** `step6/prompt.md` (original language only; no book text). Encodes the role
  (a startup operating coach that designs evidence-generating experiments), the hard guardrails
  (stage-appropriate tasks only; never recommend building/scaling before the relevant stage; every task
  must test an assumption and name the evidence it produces; always honor the diagnosis's "do not do
  yet"), and the **strict output contract** (emit only the schema).
- **Input context (user message):**
  - Structured founder context: `startup_profiles` (one_liner, icp, problem, current_stage) +
    relevant `onboarding_responses.structured_context`.
  - The `DiagnosisResult`: `current_stage`, `confidence`, `weakest_evidence`, `riskiest_assumption`,
    `next_milestone`, `do_next`, `do_not_do_yet`.
  - The high-risk `assumptions` row (statement, category).
  - A short recent-evidence digest (so it does not propose collecting evidence the founder already has).
  - The retrieved `knowledge_cards` (action_template for the stage + guardrail cards), each rendered as
    `{title, principle, diagnostic_rule, evidence_required, anti_pattern, suggested_actions}`.
- **Output schema:** `step6/action-plan.schema.json` via tool use. The model returns `plan_summary` +
  `tasks[]` (content fields only). Server assigns ids/status (see §3/§4).
- **Guardrails (defense in depth):**
  1. *In the prompt* — explicit stage rules + "what not to do yet".
  2. *In zod validation* — task count, stage match, timebox bounds, required fields.
  3. *Deterministic post-check* — block "build/billing/scale" verbs at early stages; cap task count;
     ensure each task names ≥1 evidence type that maps to the `EvidenceType` enum (foundation §0.6).
- **AI write route safety (one line):** runs server-side with the service-role key, scoped to the
  authenticated founder's `startup_id`; the LLM output is zod-validated before any DB write.

---

## 7. Acceptance criteria

1. After a diagnosis is written, a **draft** `action_plans` row + 3–6 `tasks` are auto-created, and the
   active `loop_cycles.action_plan_id` is set to the new plan.
2. Every persisted task validates against the `ActionPlanTask` contract: non-empty `title`,
   `why_it_matters`, `success_criteria`; `stage === diagnosis.current_stage`; `evidence_to_collect`
   non-empty; `timebox_days` integer in 1–30; `status='todo'`.
3. The plan's `riskiest_assumption_id` references the high-risk `assumptions` row from the diagnosis, and
   tasks whose `assumption_tested` matches it are resolved to that assumption id.
4. **Stage guardrail holds:** for a startup diagnosed at `idea_verification` or `customer_problem_fit`,
   no generated task instructs building the full product, billing, or paid-scale activities.
5. **Accept** flips `status` `draft → active`, writes a `timeline_events('action_plan_accepted')`, and
   the dashboard "Current action plan" section renders the active plan's tasks.
6. **Edit/Delete/Add** persist and re-validate; deleting the last task is blocked (`last_task`).
7. **Regenerate** archives the prior draft and produces a fresh draft without leaving two non-archived
   drafts on the same cycle.
8. Malformed/guardrail-violating LLM output never persists a partial plan; the founder sees a clear
   "Try again" error.
9. All writes are RLS-safe: a founder cannot generate or edit a plan for a `startupId` they don't own.

---

## 8. Test plan

### Manual walkthrough (the loop slice)
1. Complete onboarding + diagnosis (steps 3–4) for a seeded SaaS startup at `customer_problem_fit`.
2. Confirm a draft plan appears (auto), themed to the riskiest assumption, with interview/validation
   tasks (e.g. "Run N problem interviews") — not "set up Stripe".
3. Edit one task's `success_criteria`; delete a task; add a task → all persist; last-task delete blocked.
4. Accept the plan → status `active`; dashboard shows it; CTA becomes "Capture evidence".
5. Regenerate from a fresh diagnosis → old draft archived, new draft present.

### Automated
- **Unit (zod/guardrail):** feed canned LLM outputs — valid, too-many-tasks, wrong-stage task,
  `timebox_days=0`, "build the product" at `idea_verification` → assert accept/reject and that nothing
  persists on reject.
- **Pipeline (mocked Anthropic):** stub the Opus call; assert the transaction inserts plan+tasks and sets
  `loop_cycles.action_plan_id`, and that a failure mid-transaction rolls back fully.
- **AuthZ:** call generate/accept with a `startupId` owned by another founder → `forbidden`, no writes.
- **Contract conformance:** assert every persisted task object matches the `ActionPlanTask` zod schema.

---

## 9. Risks & edge cases

- **No open loop cycle (step4 seam).** If step4 hasn't opened a cycle, generation must fail cleanly
  (`no_open_cycle`) rather than create an orphan plan. (See §11.)
- **LLM proposes out-of-stage or premature tasks.** Caught by zod + deterministic post-check; never
  persisted.
- **Assumption text drift.** The LLM may paraphrase the assumption so it no longer string-matches. Keep
  the text in `assumption_tested` and still set the plan-level `riskiest_assumption_id` so the link is
  never lost.
- **Duplicate drafts.** Enforce "≤1 non-archived plan per active cycle" at the application layer (archive
  before regenerate); consider a partial unique index in step1 (§11).
- **Founder deletes all tasks.** Blocked (`last_task`) — a plan must have ≥1 task.
- **Latency.** Opus can take 5–20s; show skeletons and keep the request idempotent per
  (diagnosisId, cycle) so a double-submit doesn't create two drafts.
- **Token budget.** Cap retrieved cards (~20) and trim onboarding context to the structured digest.
- **Stale diagnosis.** If a newer diagnosis exists for the startup, generation should plan from the
  latest one tied to the active cycle (reject mismatched `diagnosisId`).

---

## 10. Effort & sub-task sequencing

1. **Schema + zod** — write `action-plan.schema.json`; create the zod mirror; add the
   generated-shape→contract mapping helper (assign ids/status on persist).
2. **Prompt** — write `prompt.md`; assemble the context builder (founder + diagnosis + cards digest).
3. **Card retrieval** — query for `action_template` + guardrail cards by stage; cap/rank.
4. **Generate route** — `POST /api/action-plan/generate`: authz → load → guard cycle → retrieve → Opus
   (tool use) → zod → guardrail post-check → assumption resolution → transactional persist → timeline.
5. **Auto-trigger hook** — expose the route so step4 calls it after a diagnosis persists (mode='auto').
   (Coordinate the exact call site with step4 — see §11.)
6. **Server actions** — accept / updateTask / deleteTask / addTask / regenerate, all ownership-checked.
7. **UI** — `PlanReviewPage` + components + all states (no-cycle / generating / draft / active / edit /
   error); dashboard "ready" banner; CTAs.
8. **Guardrail + tests** — deterministic post-check; unit + pipeline + authz tests; contract conformance.
9. **Wire-through check** — accept a plan, confirm step5 renders it and step7 can read tasks +
   `evidence_to_collect`.

---

## 11. Open questions / decisions to confirm

1. **Auto vs manual generation (cross-step).** Default adopted: **auto-generate a draft on diagnosis;
   founder accepts/edits before active.** This satisfies both "auto after diagnosis" and the
   "view/accept/edit" requirement. Confirm with the orchestrator (alternative: manual-only "Generate
   plan" button — simpler, but the loop feels less automatic).
2. **Who opens the `loop_cycle` (step4 seam).** This plan assumes **step4 opens the active cycle**
   (status='active', action_plan_id=null) when it writes the diagnosis, and step6 only sets
   `action_plan_id`. If step4 instead leaves cycle-opening to step6, move that insert here. Must be
   reconciled with the step4 author.
3. **`action_plans.status` / `loop_cycles.status` enums** are not in `contracts.json`. Proposed:
   plan = `draft|active|completed|archived`; cycle = `active|closed`. **step1 owns the DDL** — confirm
   these values so steps 5/6/7 agree.
4. **Assumption status nudge on accept.** Proposed: set the tested assumption `untested → testing` when
   the plan is accepted. Confirm (or leave status changes solely to step7's weekly review).
5. **Uniqueness guarantee.** Should step1 add a partial unique index
   `loop_cycles(startup_id) WHERE status='active'` and/or "one non-archived plan per cycle"? Recommended.
6. **Task count band.** Proposed 3–6 tasks per plan (focus over breadth, per the "today's focus" product
   principle). Confirm the band.
7. **`assumption_tested` storage.** Contract says "assumption id **or** text". We store the id when it
   resolves, else text. Confirm the dashboard/step7 can handle both forms when linking.
