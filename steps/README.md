# Build Steps — AI Startup Operating Framework (SaaS Plugin MVP)

This folder turns `idea/MVP_Build_Steps.md` into detailed, dependency-ordered build plans
that are concrete enough to start the **design phase (UI, DB, API, prompts)** and **implementation**.

## How this folder was produced

1. `step0-foundation/` was written first. It locks every cross-cutting decision (tech stack,
   diagnosis mechanism, canonical database schema, shared data contracts, auth/RLS, conventions).
   **Read it before any individual step** — all steps depend on it.
2. Each `stepN/` plan was then produced against that foundation so the plans stay consistent
   (same table shapes, same API/JSON contracts, same stack).

## Build order & dependencies

```
step0-foundation  (decisions, schema, contracts)  ── root, read first
        │
        ▼
   step1  Database schema + Auth + RLS  ───────────────┐
        │                                              │
        ├──────────────► step2  Seed knowledge cards   │ (needs knowledge_cards table)
        │                                              │
        ├──────────────► step3  Onboarding diagnosis   │ (needs tables)
        │                          │                   │
        │                          ▼                   │
        └──────────────► step4  Diagnosis API ◄────────┘ (needs schema + cards + onboarding)
                                   │
                 ┌─────────────────┼───────────────────┐
                 ▼                 ▼                     ▼
            step5 Dashboard   step6 Action plan     (consume diagnosis result)
                                   │
                                   ▼
                              step7 Evidence capture + Weekly review  (needs tasks + decisions)

   step8  Research report generator  ── depends only on step1; DEFERRABLE (Phase 1.5).
                                         Not part of the first working loop.
```

**Critical path for the first working loop:** step1 → step2 → step3 → step4 → step5 → step6 → step7.
**step8 is intentionally off the critical path** (it was scope-creep in the original doc; kept here but flagged).

## Folder structure

```
steps/
  README.md                     ← this file
  step0-foundation/
    foundation.md               ← locked decisions, schema, contracts (AUTHORITATIVE)
    contracts.json              ← machine-readable shared data contracts
    reconciliation.md           ← cross-step decisions resolved after the plans were written (READ 2nd)
  step1/  plan.md (+ schema.sql, rls.sql)
  step2/  plan.md (+ knowledge-card.schema.json, seed-card-examples.json)
  step3/  plan.md
  step4/  plan.md (+ diagnosis-output.schema.json, prompt.md)
  step5/  plan.md
  step6/  plan.md (+ action-plan.schema.json, prompt.md)
  step7/  plan.md
  step8/  plan.md (+ research-report.schema.json, prompt.md)
```

## Standard per-step plan template

Every `stepN/plan.md` follows the same sections so they are easy to execute:

1. **Objective & scope** — what this step delivers; what it explicitly does NOT cover.
2. **Dependencies & unblocks** — what must exist first; what this step enables.
3. **Database design** — tables/columns/indexes/RLS this step touches (referencing the foundation schema).
4. **API / server design** — routes, request/response shapes, validation, error handling.
5. **UI design** — screens, components, states (empty/loading/error/success), and the user flow.
6. **AI / prompt design** — model, system prompt, input context, output schema, guardrails (AI steps only).
7. **Acceptance criteria** — testable "definition of done".
8. **Test plan** — how to verify (manual + automated).
9. **Risks & edge cases.**
10. **Effort & sub-task sequencing** — ordered checklist to build the step.
11. **Open questions / decisions to confirm.**

## Status

| Step | Title | Critical path | Status |
|---|---|---|---|
| 0 | Foundation (decisions, schema, contracts) + reconciliation | root | done |
| 1 | Database schema + Auth + RLS | yes | plan done (schema.sql + rls.sql) |
| 2 | Seed first 50 knowledge cards | yes | plan done (16/50 sample cards written) |
| 3 | Onboarding diagnosis form/chat | yes | plan done |
| 4 | Diagnosis API route | yes | plan done (+ prompt + output schema) |
| 5 | Founder dashboard | yes | plan done |
| 6 | Action plan generator | yes | plan done (+ prompt + schema) |
| 7 | Evidence capture + weekly review | yes | plan done |
| 8 | Research report generator | no (deferrable) | plan done (+ prompt + schema) |

> After the per-step plans were written, cross-step decisions were reconciled — see
> `step0-foundation/reconciliation.md` (schema deltas, status-enum alignment, the re-runnable
> diagnosis pipeline, and the loop-cycle state machine).

## Notes

- This `steps/` folder lives at the repo root (the actionable build plan), separate from `idea/`
  (the strategy/brainstorming). Move it under `idea/` if you prefer everything together.
- Review fixes from the prior assessment are folded in: a `founders`/auth layer + RLS,
  an account/subscription registry, a `decisions` table, a pinned diagnosis mechanism,
  and step8 (research) marked deferrable.
