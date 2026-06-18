# Cross-step reconciliation log

The four step-plan groups were produced in parallel against `foundation.md`. Each flagged
cross-step decisions rather than silently diverging. This file records how those were resolved.
**It is authoritative and sits on top of `foundation.md`.** Where this file and an individual
`stepN/plan.md` disagree, this file wins until the plan is updated.

Resolved on: 2026-06-18.

---

## A. Schema deltas applied to `step1/schema.sql` (and `step1/plan.md`)

These columns/enums were requested by consuming steps and have been merged into the canonical DDL.
They are **persistence/provenance fields** — most are NOT part of the wire/LLM contracts in
`contracts.json` (which stay unchanged). The persisted row still satisfies its contract; these are extra.

| Table | Added / changed | Requested by | Why |
|---|---|---|---|
| `onboarding_responses` | + `status` (`pending`/`extracted`/`failed`), + `extraction_model`, + `updated_at` (+ trigger) | step3, step4 | Track the AI extraction lifecycle and which model ran it |
| `diagnoses` | + `model`, + `card_ids uuid[]`, + `raw_confidence`, + `guardrail_applied`, + `riskiest_assumption_id` (FK→assumptions) | step4 | Reproducibility + the deterministic guardrail layer + a structured link to the assumption |
| `action_plans` | `status` now `draft`/`active`/`completed`/`archived`, **default `draft`** | step6 | Plans are auto-generated as a **draft** on diagnosis, then the founder accepts → `active` |
| `loop_cycles` | `status` now **`active`/`closed`** (was `open`/`closed`), default `active` | step6, step7 | Naming conflict — the plans use `active`; schema was aligned to the plans (30+ refs vs 1) |
| `weekly_reviews` | + `loop_cycle_id` (FK→loop_cycles) | step7 | The review explicitly closes a specific cycle |
| `decisions` | + `loop_cycle_id` (FK→loop_cycles) | step7 | A decision is traceable to the cycle it came from |
| `research_reports` | + `report_mode` (`knowledge_only`/`web_search`), + `model`, + `status` (`draft`/`applied`/`archived`) | step8 | MVP runs `knowledge_only`; lifecycle tracks whether the report was applied to the OS |

Unchanged-but-confirmed: `tasks` carries a denormalized `startup_id` (in addition to `action_plan_id`)
so RLS uses one uniform predicate; `assumptions.linked_evidence_ids` and `decisions.based_on_evidence_ids`
are `uuid[]` soft refs (no array-element FK in Postgres — integrity enforced in app/zod).

## B. Contract clarification (applies to step4, step6, step8)

The **model/tool output schema** for an AI step is the *generated subset* of its contract: it omits
server-assigned fields (`id`, `startup_id`, `created_at`) and DB-only provenance. The route assigns those
on persist, so the **stored row matches the `contracts.json` shape**. Also: numeric bounds
(`confidence` 0..1, `stage_scores` 0..1, `strength` 1..9) are enforced in the **zod layer**, not the JSON
schema, because Anthropic structured-output schemas strip `minimum`/`maximum`. See `step4/diagnosis-output.schema.json`.

## C. Re-diagnosis must see new evidence (step4 ↔ step7) — RESOLVED (step4 plan patched)

step7 closes a `loop_cycle` and re-runs step4 to open the next one. step4 already exposes this:
`POST /api/diagnose` takes `reason ∈ { onboarding, manual_refresh, evidence_update }`, derives `startup_id`
from the session, and reuses one retrieve→Claude→validate→guardrail→persist pipeline for all paths
(`evidence_update` is the step7 re-diagnosis path).

**Gap found during reconciliation and fixed:** step4's first draft assembled the model context from
`onboarding_responses` ONLY (its §3.6 Reads / §4.2 step 1). That makes re-diagnosis pointless — evidence
captured in step7 lives in `evidence_items`, not in the onboarding row, so the diagnosis would never move.
**step4 §3.6 and §4.2 have been patched** to also read `evidence_items` + current `assumptions` for the
startup, fold them into the context, and **recompute `structured_context.signals` over the full evidence
set** (step3 §4.4 rule) so the guardrails judge the whole evidence base.

Net: first diagnosis is onboarding-heavy; re-diagnosis is evidence-heavy; same pipeline. No `weekly_reviews`
read is needed for diagnosis — the review's effects are already materialized as evidence/assumption rows
before re-diagnosis runs.

## D. Loop-cycle ownership & transitions — RESOLVED

- **step4 opens** the `loop_cycle` (sets `diagnosis_id`, `status='active'`).
- **step6** sets `loop_cycles.action_plan_id` on the active cycle (the FK lives on `loop_cycles`;
  there is no `loop_cycle_id` on `action_plans`).
- **step7** closes the cycle (`status='closed'`, `closed_at=now()`), writes the `weekly_reviews` +
  `decisions` rows (both carrying `loop_cycle_id`), then triggers re-diagnosis (C), which opens the next cycle.

## E. Knowledge-card ownership across steps — confirmed

`knowledge_cards.card_type` routes content to the step that consumes it:
- step4 diagnosis retrieves `stage_definition`, `stage_gate`, `evidence_strength`, `warning_rule` (29 cards; no vector search).
- step6 action-plan generation uses `action_template` (5 cards).
- step5 SaaS checklist uses `saas_ops` (6 cards).
- step7 evidence/interview help uses `interview_rule` (10 cards).
step2 must seed all seven types usefully. `diagnosis_questions` (the 11 onboarding questions) are seeded by step2's loader.

## F. Still-open PRODUCT decisions (your call — not blockers)

These are genuine product choices left for you; defaults are noted:
1. **accounts editor in MVP?** step5's SaaS checklist reads the registry; whether a full accounts CRUD
   ships in the first cut or just a read-only checklist seeded from onboarding Q9. *Default: read-only checklist first.*
2. **Sonnet assists in step7** (summarize interview notes / cluster evidence / draft the review) — in the
   first cut or fast-follow? *Default: ship manual capture first; assists fast-follow.*
3. **Weekly-review cadence trigger** — what marks a review "due" (7 days since last? since cycle open?).
   *Default: 7 days since the cycle opened.*
4. **`accounts.category` vocabulary** — free text vs a controlled list derived from the `saas_ops` cards.
   *Default: controlled list from the saas_ops cards.*
5. **Research-created tasks** need an `action_plan_id` (tasks can't be orphaned). step8 should attach them
   to the current active plan or create a lightweight "research follow-ups" plan. *Default: attach to active plan.*

## G. Net effect

The 8 step plans + foundation are now mutually consistent: one schema (18 tables, RLS on all),
one set of status enums, one loop state machine, and one diagnosis pipeline reused across steps 4/6/7/8.
Build order is unchanged: `step1 → step2 → step3 → step4 → step5 → step6 → step7`, with `step8` deferrable.
