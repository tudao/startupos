# Step 7 — Evidence Capture + Weekly Review (closes the loop)

> Conforms to `step0-foundation/foundation.md` and `step0-foundation/contracts.json`. Deviations or
> shapes the foundation does not pin down are flagged in **§11 Open questions / decisions to confirm**.

This step **closes the loop**. The founder records evidence from executing the action plan, then a weekly
review folds that evidence back into the operating context: it persists a **decision** (to the `decisions`
table — the fix the foundation called out), updates assumptions and stage, closes the active
`loop_cycle`, and re-triggers diagnosis → step6 so the **next action plan appears**.

---

## Canonical loop-cycle state machine (stated verbatim in steps 5, 6, 7)

```
[step4] Diagnosis produced
    └─ insert diagnoses
    └─ write riskiest_assumption -> assumptions
    └─ OPEN loop_cycles  { status:'active', diagnosis_id:set, action_plan_id:null, opened_at:now }
            │
[step6] Action plan generated (auto, DRAFT) -> Accept -> action_plans.status='active'
    └─ LINK: set loop_cycles.action_plan_id = action_plans.id   ← FK lives on loop_cycles
            │
[step7] EVIDENCE CAPTURE — founder records evidence_items
    └─ insert evidence_items { startup_id, type, content, strength(1..9), linked_assumption_id? }
    └─ append timeline_events('evidence_added')
    └─ (optional Sonnet) summarize interview notes / cluster evidence — founder-reviewable
            │
[step7] WEEKLY REVIEW — the loop closes here
    └─ insert weekly_reviews (the 7 answers)
    └─ PROMOTE decision -> decisions row  { decision, context, rationale, based_on_evidence_ids[], decision_type }
    └─ UPDATE assumptions  (assumption_strengthened -> 'supported', assumption_weakened -> 'weakened'/'invalidated')
    └─ UPDATE startup_profiles.current_stage  (only if the review/decision moves it)
    └─ CLOSE active loop_cycle { status:'closed', closed_at:now }
            │
    └─ TRIGGER re-diagnosis (step4 re-runnable pipeline)
            └─ OPENS the next loop_cycle  ──►  [step6] generates the NEXT action plan
                                              ──►  founder lands on the dashboard with a fresh focus
```

**Load-bearing facts this step honors:**
1. The review's **decision must be persisted to `decisions`** (not just stored as
   `weekly_reviews.decision` text). The `decision_type` is chosen by the founder from the six enum values
   so it stays reviewable.
2. There is **no `loop_cycle_id` on `weekly_reviews`** in the inventory. The review is tied to the
   startup's currently-**active** `loop_cycle` at submit time (the row it closes). Adding an explicit
   `loop_cycle_id` column is flagged in §11, not done silently.
3. `evidence_items` link to the **startup** (and optionally an `assumption`) — never directly to a loop or
   a task. The task's `evidence_to_collect[]` only *seeds the form*; the stored row references the
   assumption.
4. Closing the cycle triggers **re-diagnosis** (the default per the foundation loop diagram: "review
   evidence → update stage/assumptions → next plan"), which reuses step4's pipeline and opens the next
   cycle; step6 then produces the next plan.

---

## 1. Objective & scope

### Objective
Let the founder (a) capture evidence of any supported type with a strength rating and optional assumption
link, and (b) run a weekly review that persists a decision, updates assumptions/stage, closes the active
loop cycle, and re-triggers the next loop.

### In scope
- **Evidence capture** for all seven `EvidenceItem` types: `interview_note`, `customer_quote`, `metric`,
  `campaign_result`, `payment_signal`, `prototype_feedback`, `observation`, each with the **1–9 strength
  ladder** and optional `linked_assumption_id`.
- **Weekly review** asking the seven questions (mapped to the `WeeklyReview` contract) plus a
  founder-selected `decision_type`.
- **Loop closure:** insert `weekly_reviews`; promote the decision to `decisions`; update `assumptions`
  status; update `startup_profiles.current_stage` if moved; close the active `loop_cycle`; trigger
  re-diagnosis → next plan.
- **Optional AI assists (Sonnet):** summarize long interview notes, cluster related evidence, and draft a
  first-pass weekly review from the week's evidence — **always founder-reviewable and editable** before
  anything is written.

### Explicitly NOT in scope
- Generating the next action plan (step6) or recomputing the diagnosis (step4). Step7 **triggers** them;
  it does not implement them.
- The dashboard rendering (step5).
- Bulk import / file upload of transcripts (capture is text-first in MVP; an "paste notes" box covers
  interview notes). Attachments are a follow-on (§11).
- Editing historical decisions / a full decision-log management UI (the review writes decisions; a
  read-only decision log can live on the dashboard later).

---

## 2. Dependencies & unblocks

### Requires
- **step1** — tables + RLS: `evidence_items`, `weekly_reviews`, `decisions`, `assumptions`,
  `startup_profiles`, `loop_cycles`, `timeline_events`, `diagnoses`, `tasks`.
- **step6** — produces `tasks` whose `evidence_to_collect[]` seed the capture form, and the active plan
  whose loop cycle this review closes.
- **step4** — must expose a **re-runnable** diagnosis pipeline (not onboarding-only) so closing the cycle
  can re-diagnose and open the next cycle. (Seam flagged in §11.)
- Foundation env: `ANTHROPIC_API_KEY`, `SUPABASE_SERVICE_ROLE_KEY` (server-only) for the optional Sonnet
  assists and privileged writes.

### Unblocks
- **The whole loop.** After a weekly review, re-diagnosis runs and step6 generates the next plan; the
  founder returns to the dashboard (step5) with a fresh focus. This step is what makes the product a
  *loop* and not a one-shot diagnosis.

---

## 3. Database design

No new tables. Step7 **writes** the following (DDL/enums owned by step1; shapes from the foundation).

### `evidence_items` (insert) — matches the `EvidenceItem` contract
Contract: `id`, `startup_id`, `type`, `content`, `linked_assumption_id?`, `strength` (1..9), `source?`,
`captured_at`.

| Column | Source | Notes |
|---|---|---|
| `id` | server | |
| `startup_id` | server (ownership-checked) | from `auth.uid()` → `startup_profiles` |
| `type` | form select | `EvidenceType` enum |
| `content` | form textarea | the note/quote/metric/observation text |
| `linked_assumption_id` | form select (optional) | the startup's assumptions; default = the riskiest one |
| `strength` | form (1–9 ladder picker) | integer 1..9; labels from foundation §0.5 |
| `source` | form (optional) | e.g. "Interview w/ Acme founder", "Stripe", "PostHog" |
| `captured_at` | server `now()` (founder may backdate) | ISO |

On insert: also append `timeline_events('evidence_added', { evidence_id, type, strength, linked_assumption_id })`,
and append the new id to the linked assumption's `linked_evidence_ids` (or rely on a live count — §11).

### `weekly_reviews` (insert) — matches the `WeeklyReview` contract
Contract: `id`, `startup_id`, `week_of`, `what_i_did`, `evidence_collected`, `what_surprised_me`,
`assumption_strengthened?`, `assumption_weakened?`, `decision?`, `next_focus`.

| Column | Maps to question | Notes |
|---|---|---|
| `week_of` | (date) | ISO date of the week start (default current week's Monday) |
| `what_i_did` | "What did you do this week?" | |
| `evidence_collected` | "What evidence did you collect?" | free text; the structured evidence lives in `evidence_items` |
| `what_surprised_me` | "What surprised you?" | |
| `assumption_strengthened` | "Which assumption became stronger?" | optional; assumption id or text |
| `assumption_weakened` | "Which assumption became weaker?" | optional; assumption id or text |
| `decision` | "What decision should be made?" | text; **promoted to `decisions`** (below) |
| `next_focus` | "What should happen next?" | feeds the next loop's framing |

### `decisions` (insert) — the loop-closing write the foundation added
Contract: `id`, `startup_id`, `decision`, `context`, `rationale`, `based_on_evidence_ids[]`,
`decision_type`, `revisit_date?`, `created_at`.

**Promotion mapping (WeeklyReview.decision → Decision):**
| `decisions` column | Source |
|---|---|
| `decision` | `weekly_reviews.decision` text |
| `context` | assembled: current stage + the riskiest assumption + "what surprised me" |
| `rationale` | derived from `assumption_strengthened`/`assumption_weakened` + `what_i_did` (founder can edit) |
| `based_on_evidence_ids` | the evidence ids the founder captured this cycle (multi-select in the review step) |
| `decision_type` | **founder-selected** from `pivot|persevere|narrow|pause|scale|research` (keeps it reviewable; not inferred silently) |
| `revisit_date` | optional founder input |
| `created_at` | server | |

If `weekly_reviews.decision` is blank, no `decisions` row is written (a review without a decision is
allowed; flagged in §11).

### `assumptions` (update)
- The assumption named in `assumption_strengthened` → status toward `supported` (or `testing→supported`).
- The assumption named in `assumption_weakened` → status `weakened` (or `invalidated` if the founder marks
  it so).
- These are resolved to `assumptions.id` when the field matches a known statement; otherwise stored as
  text on the review and **no** status change is applied (can't update an assumption we can't identify).

### `startup_profiles` (conditional update)
If the decision/review implies a stage move, update `startup_profiles.current_stage`. **Default behavior:**
do **not** hand-set the stage here — let the **re-diagnosis** recompute it from the now-updated evidence
(authoritative path). Only set it directly when the founder explicitly chooses a stage in the review
(advanced option). Flagged in §11.

### `loop_cycles` (update — close)
`UPDATE loop_cycles SET status='closed', closed_at=now() WHERE id=$activeCycleId`. Also set the active
`action_plans.status='completed'` for that cycle. (`loop_cycles.status` enum `active|closed` and
`action_plans.status` enum are owned by step1 — see step6 §3.)

### `timeline_events` (append)
`evidence_added` (per evidence), `weekly_review_completed`, `decision_made`, `loop_cycle_closed`, and
(after the trigger) `rediagnosis_started` / next `diagnosis_completed`.

### RLS / access
All writes run **server-side with the service-role key**, scoped to the authenticated founder's
`startup_id` (resolved from `auth.uid()`; never trust a client-supplied `startup_id`). Optional Sonnet
assists are server-side; their output is **draft only** and never written without the founder submitting.

---

## 4. API / server design

Server Actions for the founder-driven writes; a Route Handler only for the optional AI assists.

### 4.1 Evidence capture — Server Action `addEvidence`
```ts
addEvidence(input: {
  type: EvidenceType;
  content: string;
  strength: number;            // 1..9
  linkedAssumptionId?: string;
  source?: string;
  capturedAt?: string;         // default now
}): Promise<{ data: EvidenceItem | null, error }>
```
- zod-validate (`type` in enum, `strength` int 1..9, `content` non-empty).
- Ownership check; insert `evidence_items`; append timeline; update assumption link; `revalidatePath`
  dashboard + evidence list.
- `listEvidence(filter?)` server loader for the repository view (by type / assumption / strength).
- `updateEvidence` / `deleteEvidence` (founder can correct mistakes) with ownership checks.

### 4.2 Weekly review submit — Server Action `submitWeeklyReview` (transactional, loop-closing)
```ts
submitWeeklyReview(input: {
  weekOf?: string;
  whatIDid: string;
  evidenceCollected: string;
  whatSurprisedMe: string;
  assumptionStrengthenedId?: string;   // id or text
  assumptionWeakenedId?: string;       // id or text
  decision?: { text: string; type: DecisionType; rationale?: string;
               basedOnEvidenceIds: string[]; revisitDate?: string };
  nextFocus: string;
  stageOverride?: Stage;               // advanced; default undefined => let re-diagnosis decide
}): Promise<{ data: { reviewId, decisionId?, closedCycleId }, error }>
```
**Transaction (server, service role):**
1. **AuthZ** — resolve startup from `auth.uid()`; find the **active** `loop_cycles` row. If none →
   `error.code='no_open_cycle'`.
2. zod-validate inputs; enforce the seven required answers (`assumption_*` and `decision` optional).
3. Insert `weekly_reviews`.
4. If `decision` present → insert `decisions` (promotion mapping in §3); else skip.
5. Update `assumptions` statuses for the resolved strengthened/weakened ids.
6. If `stageOverride` → update `startup_profiles.current_stage` (otherwise leave to re-diagnosis).
7. Set `action_plans.status='completed'` for the cycle; `UPDATE loop_cycles SET status='closed',
   closed_at=now()`.
8. Append `timeline_events` (`weekly_review_completed`, `decision_made`, `loop_cycle_closed`).
9. **Trigger the next loop** (see 4.4). Return ids.
   - All of 3–8 in one DB transaction; the trigger (9) runs after commit so a slow re-diagnosis cannot
     roll back the review.

### 4.3 Optional AI assists — `POST /api/evidence/assist`
Server route, model **Sonnet** (`claude-sonnet-4-6`), high-volume/cheap (foundation §0.2). Modes:
- `summarize_notes` — condense a long interview note into key points + candidate `customer_quote`s
  (returns suggestions; founder picks which to save as separate `evidence_items`).
- `cluster_evidence` — group this cycle's evidence by theme/assumption (read-only insight panel).
- `draft_weekly_review` — pre-fill the seven answers from the week's `evidence_items` + the active plan.
Output is zod-validated and returned as **draft suggestions only**; nothing persists until the founder
submits the form. Same RLS scoping (service role, founder's `startup_id`).

### 4.4 Next-loop trigger (how "next action plan appears" is wired)
After `submitWeeklyReview` commits, the server calls the **re-diagnosis** entrypoint (step4's re-runnable
pipeline) for the startup:
- step4 recomputes the `DiagnosisResult` from the now-updated context (new evidence, updated assumptions,
  possibly new stage), inserts a fresh `diagnoses` row, writes the new riskiest `assumptions`, and
  **opens the next `loop_cycle`** (`status='active'`, `action_plan_id=null`).
- The post-diagnosis hook then calls step6's `POST /api/action-plan/generate` (mode='auto') to create the
  **next draft action plan** and link it to the new cycle.
- The founder is routed to the updated diagnosis result → dashboard, where the new plan awaits review.

This is the **only** place the loop re-arms. (Default = re-diagnose each cycle; the alternative of skipping
re-diagnosis and re-generating a plan against the same diagnosis is flagged in §11.)

### Error codes
`forbidden` · `no_open_cycle` · `validation_failed` · `assist_failed` · `rediagnosis_failed`
(review still committed; surfaced as "Your review was saved — preparing your next plan failed, retry").

---

## 5. UI design

Two surfaces, both reachable from the dashboard CTAs: **Evidence capture** and **Weekly review**.

### 5.1 Evidence capture
Route `app/(app)/evidence/page.tsx` (repository + add). A quick-add can also open as a sheet from the
dashboard / a plan task ("Add evidence for this task" prefills `type` + links the riskiest assumption).

```
<EvidencePage>
  <EvidenceHeader>                 // count + filter (type / assumption / strength)
  <AddEvidencePanel>
    ├─ <TypeSelect>                // 7 EvidenceType options w/ icons + helper text
    ├─ <ContentTextarea>          // "paste your note / quote / metric / observation"
    ├─ <StrengthLadderPicker>     // 1–9 with the ladder labels (opinion … repeatable economics)
    ├─ <AssumptionSelect>         // optional; defaults to the riskiest assumption
    ├─ <SourceInput>              // optional
    ├─ <CapturedAtInput>          // optional backdate
    ├─ <AssistButton: summarize>  // (Sonnet) only shown for interview_note; suggests quotes
    └─ <SaveEvidenceButton>
  <EvidenceRepository>
    └─ <EvidenceRow> × N          // type icon, strength chip (number+label), snippet, assumption tag,
                                  //   source, captured_at; row actions Edit/Delete
  <ClusterInsightPanel>           // optional (Sonnet) read-only "themes in your evidence"
```

**Strength picker behavior:** shows all 9 rungs with labels; selecting a rung shows a one-line definition
so founders rate honestly (a compliment is a 1–3, a payment is a 7). This is a core honesty surface.

### 5.2 Weekly review
Route `app/(app)/review/page.tsx` — a guided, single-screen (or stepped) form ending in loop closure.

```
<WeeklyReviewPage>
  <ReviewHeader>                  // "Weekly review — week of <date>"; shows this cycle's plan + riskiest assumption
  <DraftWithAIButton>            // optional (Sonnet) draft_weekly_review -> prefills the 7 answers (editable)
  <ReviewForm>
    ├─ Q1 <WhatIDid>
    ├─ Q2 <EvidenceCollected>     // + inline "evidence captured this week" list (read from evidence_items)
    ├─ Q3 <WhatSurprisedMe>
    ├─ Q4 <AssumptionStrengthened> // select from this startup's assumptions (or free text)
    ├─ Q5 <AssumptionWeakened>     // select; choosing one offers "mark weakened / invalidated"
    ├─ Q6 <DecisionBlock>          // the decision that gets persisted to `decisions`:
    │     ├─ <DecisionText>
    │     ├─ <DecisionTypeSelect>  // pivot | persevere | narrow | pause | scale | research (required if decision text present)
    │     ├─ <EvidenceMultiSelect> // based_on_evidence_ids (this cycle's evidence)
    │     ├─ <RationaleText>
    │     └─ <RevisitDateInput>    // optional
    └─ Q7 <NextFocus>
  <StageMoveOption>               // advanced, collapsed: "I believe my stage changed" -> stageOverride
  <SubmitReviewButton>           // primary CTA: closes the loop
  <PostSubmitState>              // "Review saved. Preparing your next diagnosis & plan…" -> redirect
```

### UI states (every surface)
| State | When | Behavior |
|---|---|---|
| **No active cycle** | `no_open_cycle` | Both surfaces show "Run your diagnosis first" + link to step3/4; review submit disabled. |
| **Empty evidence (capture)** | zero items | Repository empty state with the action plan's `evidence_to_collect` shown as suggestions to capture. |
| **Saving (evidence)** | insert in flight | Optimistic row + spinner; rollback + inline error on failure. |
| **AI assist loading** | Sonnet call | Inline "Summarizing…/Drafting…" with a skeleton; assist is dismissible; never blocks manual entry. |
| **AI assist result** | suggestions returned | Suggestions shown as **editable drafts** (checkboxes for quotes; prefilled review fields) — nothing persisted until the founder saves/submits. |
| **Review in progress** | form partially filled | Autosave draft locally (or to a draft row, §11); required-field validation on submit. |
| **Submitting review** | transaction in flight | Button → "Closing this loop…"; disabled to prevent double-submit (idempotent per active cycle). |
| **Loop closed / next loop arming** | after commit, trigger running | "Review saved — preparing your next diagnosis and plan." On `rediagnosis_failed`: "Saved, but preparing the next plan failed — Retry" (the cycle is already closed; retry re-runs the trigger only). |
| **Error** | `validation_failed` etc. | Inline field errors; the transaction never partially commits. |

### Responsive notes
- **Evidence:** desktop = add panel (left) + repository (right); mobile = add panel collapses to a
  bottom-sheet quick-add, repository stacks; strength picker becomes a full-width segmented list.
- **Review:** desktop single column max-width ~760px; mobile = stepped (one question per screen) with a
  progress indicator and a sticky "Continue"/"Submit" button so the decision step is unmissable.

### Primary call-to-action
On evidence: **Save evidence** (and "Done capturing — run your weekly review" once items exist). On the
review: **Submit & close this loop**, which is the action that re-arms the entire loop.

---

## 6. AI / prompt design (optional assists — Sonnet)

- **Model:** Claude **Sonnet** (`claude-sonnet-4-6`) — high-volume, cheaper/faster (foundation §0.2).
  Confirm the exact id at build time. These assists are **optional and always founder-reviewable**; the
  loop works without them.
- **`summarize_notes`** — system prompt: condense a raw interview note into 3–6 key points and pull 1–4
  verbatim-style candidate customer quotes; do not invent content; flag where the founder was leading the
  witness (Mom-Test-style honesty). Output: `{ key_points: string[], candidate_quotes: string[] }`
  (zod-validated). Each candidate quote the founder accepts becomes a separate `customer_quote`
  `evidence_item`.
- **`cluster_evidence`** — group the cycle's evidence by theme and by which assumption it bears on; mark
  whether each cluster strengthens or weakens that assumption. Read-only insight; never auto-writes status.
- **`draft_weekly_review`** — from the week's `evidence_items` + the active plan/diagnosis, draft the seven
  answers and a *suggested* `decision_type` with rationale. Output is a **draft** that prefills the form;
  the founder edits and is the one who submits.
- **Guardrails:** never present weak evidence as strong; never assert a decision the founder didn't make;
  keep the final decision, assumption status, and stage **founder-confirmed**. All output zod-validated
  before it touches the UI; nothing persists without an explicit founder submit.
- **AI write-route safety (one line):** server-side, service-role key, scoped to the founder's
  `startup_id`; outputs validated and treated as drafts only.

---

## 7. Acceptance criteria

1. The founder can save an `evidence_item` of **every** `EvidenceType`, with a **1–9 strength** rating and
   an optional `linked_assumption_id`; it appears in the repository and on the dashboard, and a
   `timeline_events('evidence_added')` is written.
2. The weekly review form captures all **seven** questions mapped to the `WeeklyReview` contract and
   persists a `weekly_reviews` row.
3. When a decision is entered, a **`decisions` row is created** with `decision`, `context`, `rationale`,
   `based_on_evidence_ids[]`, and a **founder-selected `decision_type`** from the six enum values.
4. Submitting the review **updates assumptions** named as strengthened/weakened (when resolvable) and
   **closes the active `loop_cycle`** (`status='closed'`, `closed_at` set) and marks its plan `completed`
   — all atomically.
5. After closing, **re-diagnosis runs**, a new `diagnoses` row + active `loop_cycle` are created, and
   **step6 generates the next draft action plan** linked to the new cycle (verified by the next plan
   appearing on the dashboard).
6. Optional Sonnet assists produce **drafts only** — no evidence, decision, assumption change, or stage
   change is written without an explicit founder submit.
7. All writes are RLS-safe: a founder cannot capture evidence or submit a review for a startup they don't
   own.
8. A review submitted with no active cycle is rejected (`no_open_cycle`) and writes nothing.

### Definition of done (the loop closes)
Starting from an active plan with captured evidence, the founder submits a weekly review with a decision →
the decision is in `decisions`, assumptions/stage are updated, the cycle is closed, and a **new diagnosis
+ next action plan** are waiting on the dashboard. The full loop
(diagnosis → plan → evidence → review → next plan) completes end to end.

---

## 8. Test plan

### Manual walkthrough (the loop closes)
1. With an active plan, capture 3 evidence items of different types/strengths, one linked to the riskiest
   assumption (e.g. a `payment_signal` strength 7).
2. Open the weekly review; optionally click "Draft with AI" and edit the prefilled answers.
3. Mark one assumption strengthened, one weakened; enter a decision with type `persevere`, select 2
   supporting evidence items, add a rationale.
4. Submit → verify: `weekly_reviews` row, `decisions` row (correct mapping + type), assumption statuses
   updated, `action_plans.status='completed'`, `loop_cycles.status='closed'` with `closed_at`.
5. Verify re-diagnosis ran: a new `diagnoses` row + a new active `loop_cycle`, and a **new draft action
   plan** appears on the dashboard.
6. Repeat a second cycle to confirm cycles chain (each review closes its own cycle, no orphans).

### Automated
- **Evidence unit:** zod validation (bad `type`, `strength=0`/`10`, empty `content`) rejects; valid saves;
  timeline + assumption link updated.
- **Review transaction (mocked re-diagnosis):** assert all of weekly_reviews/decisions/assumptions/loop
  updates commit together; force a mid-transaction failure → full rollback, nothing closed.
- **Decision promotion:** given a review with a decision, assert the `decisions` row fields match the
  mapping and `decision_type` is the founder's selection; given a blank decision, assert no `decisions`
  row.
- **Next-loop wiring (mocked step4/step6):** assert the trigger fires after commit and a failure surfaces
  `rediagnosis_failed` while the review stays committed (cycle already closed).
- **AI assist:** stub Sonnet; assert outputs are returned as drafts and never written to the DB.
- **AuthZ/RLS:** founder A cannot add evidence or submit a review for founder B's startup.

---

## 9. Risks & edge cases

- **No active cycle at review time** (step4 seam). Reject with `no_open_cycle`; never close a non-existent
  cycle or write an orphan review.
- **Re-diagnosis fails after the cycle is closed.** The review/decision are already committed (correct);
  surface `rediagnosis_failed` with a Retry that re-runs only the trigger, so the founder is never stuck
  with a closed cycle and no next plan.
- **Decision without a type.** Block submit if decision text is present but no `decision_type` chosen
  (keeps `decisions.decision_type` valid).
- **Unresolvable assumption text.** If strengthened/weakened doesn't match a known assumption, store the
  text on the review but apply no status change (can't update an unidentified assumption); surface a gentle
  "couldn't link this to a tracked assumption" hint.
- **Stage thrash.** Defaulting stage to re-diagnosis (not founder hand-setting) avoids the "changing stage
  too often" warning from the blueprint; the `stageOverride` is advanced/explicit only.
- **Double submit.** Make submit idempotent per active cycle (a second submit on an already-closed cycle is
  a no-op returning the existing review).
- **Honesty risk in AI drafts.** The draft review could overstate evidence; the founder must confirm, and
  the strength labels keep ratings honest. Never auto-promote a decision.
- **Evidence backdating.** Allow `captured_at` in the past but not the future; clamp.
- **Large interview notes.** `summarize_notes` caps input length; truncate with a notice.

---

## 10. Effort & sub-task sequencing

1. **Evidence capture** — `addEvidence`/`listEvidence`/`update`/`delete` server actions + zod; timeline +
   assumption-link writes.
2. **Evidence UI** — add panel (type select, content, **strength ladder picker**, assumption select,
   source, backdate) + repository list + states; quick-add sheet from dashboard/plan task (prefill).
3. **Weekly review form** — the seven questions + decision block (text, **type select**, evidence
   multi-select, rationale, revisit date) + advanced stage override; states.
4. **Review submit transaction** — `submitWeeklyReview`: insert review → promote decision → update
   assumptions → (optional) stage → complete plan → close cycle → timeline; all atomic.
5. **Next-loop trigger** — call step4 re-diagnosis after commit; chain to step6 auto-generate; handle
   `rediagnosis_failed` with retry. (Coordinate the exact entrypoints with step4/step6 — §11.)
6. **Optional Sonnet assists** — `POST /api/evidence/assist` (summarize / cluster / draft review),
   zod-validated, draft-only; wire the assist buttons.
7. **Tests** — evidence unit, review transaction + rollback, decision promotion, next-loop wiring, assist
   draft-only, RLS.
8. **End-to-end loop check** — run two full cycles and confirm chaining with no orphan cycles/plans.

---

## 11. Open questions / decisions to confirm

1. **What closing a loop triggers (cross-step).** Default adopted: **re-diagnosis** (step4 re-runnable)
   → opens the next cycle → step6 generates the next plan. This matches the foundation loop diagram and
   reuses one stage-scoring path. Confirm vs. the alternative (skip re-diagnosis; re-generate a plan
   against the same diagnosis — faster but the stage never updates). **Requires step4 to expose a
   re-runnable pipeline, not onboarding-only** — reconcile with the step4 author.
2. **`weekly_reviews` ↔ `loop_cycle` linkage.** The inventory has no `loop_cycle_id` on `weekly_reviews`;
   this plan ties the review to "the startup's currently-active cycle" at submit. Recommend step1 **add an
   explicit `loop_cycle_id` FK** (and similarly consider one on `decisions`) for clean history/auditing —
   flagged rather than silently added.
3. **Stage update ownership.** Default: let re-diagnosis set `current_stage`; only honor an explicit
   founder `stageOverride`. Confirm whether the founder should be able to hand-set the stage at all in the
   review.
4. **Decision optionality.** A review without a decision writes no `decisions` row. Confirm that's desired
   (vs. requiring a decision — even `persevere` — to complete a review).
5. **`based_on_evidence_ids` scope.** Proposed: only evidence captured during the current (active) cycle is
   selectable. Confirm (vs. allowing any of the startup's evidence).
6. **Assumption link maintenance.** Should `assumptions.linked_evidence_ids` be appended on evidence save,
   or should the app compute links live from `evidence_items.linked_assumption_id`? Recommend the live
   computation (single source of truth) — align with step5 §11(6).
7. **Review draft persistence.** Should an in-progress review autosave to a draft `weekly_reviews` row, or
   only client-side until submit? Recommend client-side draft until submit to avoid half-written reviews in
   the table.
8. **AI assists in MVP.** Confirm whether the Sonnet assists ship in the first cut or are deferred (the
   loop closes without them; they are explicitly optional in the assignment).
