# Step 4 — Diagnosis API route (the product's core)

> Conforms to `steps/step0-foundation/foundation.md` (esp. 0.3 mechanism, 0.6 contracts) and
> `contracts.json`. The diagnosis **mechanism is LOCKED** by foundation 0.3 (LLM-over-cards, no vector
> search at ~50 cards). This plan specifies the route, the retrieval→prompt→validate→persist pipeline, the
> deterministic guardrail, cost/eval. Companion files in this folder:
> `diagnosis-output.schema.json` (model output schema) and `prompt.md` (diagnostician prompt + injection).

---

## 1. Objective & scope

**Deliver** `POST /api/diagnose`: the single most important route in the MVP. It reads a founder's onboarding
context, retrieves relevant knowledge cards, asks **Claude Opus** for a structured `DiagnosisResult`,
runs a **deterministic guardrail post-check**, and persists the verdict across the loop's tables.

In scope:
- Route signature (method, path, auth, request/response JSON, ownership/RLS).
- The full pipeline: load context → build prompt → retrieve cards (locked filter) → call Opus (tool/JSON
  schema output) → zod-validate → **guardrail** → persist.
- Persistence side effects (per foundation 0.3): a `diagnoses` row, the `riskiest_assumption` written into
  `assumptions`, a `timeline_events` row, and **open/attach a `loop_cycle`**.
- Error / retry / timeout handling; model + token/cost notes.
- An evaluation approach to sanity-check diagnosis quality before trusting it.

Explicitly **NOT** in scope:
- Collecting onboarding answers or extracting `structured_context` (that is **step3**, which defines the
  canonical `structured_context` shape this route consumes).
- Generating the action plan (**step6**) — this route only opens the loop and records `riskiest_assumption`;
  it does **not** create `action_plans`/`tasks`.
- Reviewing new evidence / re-diagnosing on evidence (**step7**) — though the same pipeline is reused there.
- The dashboard that renders the result (**step5**).
- Seeding/authoring knowledge cards (**step2**).

---

## 2. Dependencies & unblocks

**Depends on:**
- **step1** — schema/Auth/RLS. Tables written/read: `onboarding_responses`, `knowledge_cards`, `diagnoses`,
  `assumptions`, `timeline_events`, `loop_cycles`, `startup_profiles`. RLS keyed on `auth.uid()`.
- **step2** — seeded `knowledge_cards` (the 50-card library) with the `KnowledgeCard` contract fields. The
  retrieval/guardrail assume cards of types `stage_definition`, `stage_gate`, `evidence_strength`,
  `warning_rule` exist and carry useful `diagnostic_rule` / `evidence_required`.
- **step3** — `onboarding_responses.structured_context` populated and validated against
  `StructuredContextSchema` (step3 §4.4). This route **imports that same zod schema** to read context.
- Env: `SUPABASE_SERVICE_ROLE_KEY` (server writes), `ANTHROPIC_API_KEY` (server), Supabase URL/anon for the
  session check.

**Unblocks:**
- **step5** — the dashboard reads the latest `diagnoses` row + `assumptions` + `timeline_events`.
- **step6** — the action-plan generator consumes the diagnosis (`current_stage`, `riskiest_assumption_id`,
  `loop_cycle`) to build tasks; it attaches `action_plan_id` to the open `loop_cycle`.
- **step7** — evidence review re-runs this pipeline to update stage/assumptions and close/open loops.

**Parallel reconciliation:** step1 (schema) and step2 (cards) are being planned in parallel. This plan relies
on the foundation's canonical shapes and the locked mechanism only. Cross-step items it **originates** (card
filter, guardrail rules, model/token budget) are surfaced in §11 and the summary.

---

## 3. Database design

This step **writes** (does not define DDL — step1 owns it) four tables and **reads** two.

### 3.1 `diagnoses` (insert) — must equal the `DiagnosisResult` contract (0.6)
Columns (foundation/contract): `id`, `startup_id`, `current_stage`, `confidence (numeric 0..1)`,
`confidence_rationale`, `weakest_evidence`, `riskiest_assumption`, `next_milestone`,
`do_next (text[] or jsonb)`, `do_not_do_yet (text[] or jsonb)`, `stage_scores (jsonb, nullable)`,
`created_at`.
Step4 additions to request from step1 (flagged §11): `onboarding_response_id` (provenance),
`model text` (`claude-opus-4-8`), `prompt_version text`, `card_ids uuid[]` (which cards were in-context),
`guardrail_applied jsonb` (which rules fired + adjustment), `raw_confidence numeric` (model's pre-guardrail
confidence, for eval), `usage jsonb` (token usage).
**The model output is the *generated subset*** (no id/startup_id/created_at) — the route assigns those.
**RLS:** founder-owned via `startup_id`.

### 3.2 `assumptions` (insert) — `Assumption` contract (0.6)
The `riskiest_assumption` text becomes one `assumptions` row:
`statement` ← `riskiest_assumption`, `category` ← derived (see §4.6), `risk_level` ← `'high'` (it is *the*
riskiest), `status` ← `'untested'`, `linked_evidence_ids` ← `[]`, `startup_id` ← verified id.
The new `assumptions.id` is referenced by the `diagnoses` row (and later by step6's `action_plans`).

### 3.3 `timeline_events` (insert) — append-only (0.4)
`event_type='diagnosis_created'`, `payload` jsonb = `{ diagnosis_id, current_stage, confidence,
riskiest_assumption_id, loop_cycle_id, guardrail_applied }`, `startup_id`, `created_at`.

### 3.4 `loop_cycles` (insert/attach) — one diagnose→review cycle (0.4)
On a **new** diagnosis (onboarding or a fresh loop), **open** a `loop_cycle`:
`status='open'`, `diagnosis_id` ← new diagnosis, `action_plan_id` ← `null` (step6 fills it),
`opened_at=now()`, `closed_at=null`, `startup_id` ← verified id.
If a re-diagnosis happens inside an existing open cycle (step7 path), attach the new `diagnosis_id` rather
than opening a second cycle (policy confirmed with step7 — see §11).

### 3.5 `startup_profiles` (update)
Set `current_stage` ← `diagnoses.current_stage`, bump `updated_at`. (The dashboard reads stage from here.)

### 3.6 Reads
- `onboarding_responses` — latest row for `startup_id` (`structured_context`, fallback `raw_answers`).
- `evidence_items` — all rows for `startup_id` (`type`, `content`, `strength`, `linked_assumption_id`).
  **Required so re-diagnosis sees evidence captured since onboarding** (the step7 `evidence_update` path).
  Usually empty on first diagnosis; the whole point of the loop on every diagnosis after that.
- `assumptions` — current rows for `startup_id` (`statement`, `status`, `risk_level`) so the model sees
  which assumptions were already tested/supported/weakened instead of re-deriving them.
- `knowledge_cards` — filtered (§4.3). Global read per foundation RLS (any authenticated user can `SELECT`).

### 3.7 Transactionality
Steps 3.1–3.5 are one logical unit. Wrap them in a DB transaction (a Postgres function / RPC, or sequential
service-role writes with compensating cleanup). If persistence partially fails after a successful (and paid)
model call, **do not lose the verdict**: persist `diagnoses` first; if a dependent write fails, return the
diagnosis with a `partial_persist` warning and reconcile (the diagnosis is the durable artifact).

---

## 4. API / server design

### 4.1 Route signature
- **Method / Path:** `POST /api/diagnose` (App Router Route Handler, Node runtime — needs the Anthropic SDK
  and the service-role key; **not** Edge).
- **Auth:** Supabase **session required**. `startup_id` is **derived from the authenticated founder**
  (`founders.id = auth.uid()` → their `startup_profiles.id`). A client-supplied `startupId` is accepted only
  as a hint and **must pass an ownership check** (`startup_profiles.founder_id = auth.uid()`); a foreign id
  is rejected `403`. **Never** write with a client-trusted id (foundation 0.4).
- **Idempotency / re-run:** re-calling produces a **new** `diagnoses` row (history is append-only); the
  client should not auto-loop. Optional `Idempotency-Key` header dedupes accidental double-submits within a
  short window (returns the prior result). 
- **Request JSON:**
  ```json
  { "startupId": "sp_123 (optional; server re-derives + verifies)", "reason": "onboarding" }
  ```
  `reason ∈ { "onboarding", "manual_refresh", "evidence_update" }` (provenance; "evidence_update" is the
  step7 path).
- **Response JSON (200):** the full `DiagnosisResult` (contract 0.6) plus loop linkage:
  ```json
  {
    "data": {
      "id": "dg_456",
      "startup_id": "sp_123",
      "current_stage": "customer_problem_fit",
      "confidence": 0.42,
      "confidence_rationale": "Two informal conversations suggest the pain, but there is no repeated, unprompted pain pattern and no behavioral or payment evidence; a warning rule for building-before-validation also fired.",
      "weakest_evidence": "No evidence that high-fit SaaS founders feel this pain strongly enough to switch tools.",
      "riskiest_assumption": "Solo SaaS founders feel enough pain around operating chaos to adopt a dedicated tool.",
      "next_milestone": "Complete 15 problem interviews with high-fit SaaS founders; find a repeated, unprompted pain in at least 10.",
      "do_next": [
        "Recruit 15 solo SaaS founders matching the ICP for 25-minute problem interviews",
        "Use non-leading questions; capture exact pain language and current workarounds",
        "Log each interview as evidence and tag the assumption it tests"
      ],
      "do_not_do_yet": [
        "Do not build more product or billing features",
        "Do not run paid acquisition or a public launch"
      ],
      "stage_scores": {
        "idea_verification": 0.55, "customer_problem_fit": 0.62, "problem_solution_fit": 0.18,
        "product_market_fit": 0.03, "transition_to_scale": 0.01
      },
      "created_at": "2026-06-18T10:00:00Z",
      "loop_cycle_id": "lc_789",
      "riskiest_assumption_id": "as_321",
      "guardrail": { "applied": ["confidence_cap_no_retention_for_pmf"], "raw_confidence": 0.6, "final_confidence": 0.42 }
    },
    "error": null
  }
  ```
- **Error JSON shapes:**
  | HTTP | code | when |
  |---|---|---|
  | 401 | `unauthorized` | no session |
  | 403 | `forbidden_startup` | client `startupId` not owned by founder |
  | 409 | `onboarding_incomplete` | no `onboarding_responses` row / `status` not `extracted`/`failed` |
  | 422 | `diagnosis_invalid` | model output failed zod twice (after one repair) |
  | 502 | `model_unavailable` | Anthropic 5xx/overloaded after retries |
  | 504 | `model_timeout` | call exceeded the deadline |
  | 200 + warning | `partial_persist` | diagnosis produced but a dependent write failed |

### 4.2 Pipeline (retrieval → prompt → validate → persist)

```
0. Auth + resolve startup_id (derive from session; verify ownership of any supplied id).
1. Load context:
     - latest onboarding_responses for startup_id.
     - if status='extracted': use structured_context (StructuredContextSchema, imported from step3).
     - if status='failed': fall back to raw_answers (note degraded mode).
     - if none / in_progress: 409 onboarding_incomplete.
     - ALSO load evidence_items + current assumptions for startup_id; fold them into the model context as
       an "evidence since onboarding" + "assumption ledger" block, and RECOMPUTE structured_context.signals
       over the full evidence set (same deterministic rule as step3 §4.4) so guardrails (§6) judge the whole
       evidence base. On reason='evidence_update' this new evidence is the entire point of re-diagnosing.
2. Retrieve candidate cards (LOCKED FILTER, §4.3): all cards where
     card_type IN ('stage_definition','stage_gate','evidence_strength','warning_rule').
     No vector search. No stage pre-filter. Sort by (card_type, id) for cache stability.
3. Build the request (prompt.md): system prompt + KNOWLEDGE_CARDS (cache_control:ephemeral on last cards
     block) + FOUNDER_CONTEXT (after the breakpoint) + OUTPUT_INSTRUCTION; register the diagnose_startup
     tool (input_schema = diagnosis-output.schema.json), tool_choice = that tool.
4. Call Claude Opus (claude-opus-4-8), adaptive thinking, effort:high. Read the tool_use block's input.
5. Validate with zod (DiagnosisOutputSchema): enum membership, required fields, array lengths (do_next /
     do_not_do_yet 2-5), numeric bounds (confidence 0..1, stage_scores 0..1) — bounds live HERE, not in the
     JSON schema (structured outputs strip minimum/maximum). On failure: one repair turn (prompt.md §G);
     second failure -> 422.
6. GUARDRAIL post-check (§6): deterministic rules over (structured_context.signals + model output) that can
     CAP confidence (and flag inconsistencies). Record which rules fired + the pre/post confidence.
7. Persist (one transaction, §3.7):
     a. insert diagnoses (generated subset + id/startup_id/created_at + provenance + guardrail meta).
     b. insert assumptions (riskiest_assumption -> Assumption row, risk_level=high, status=untested).
     c. update diagnoses.riskiest_assumption_id (or store the FK on insert).
     d. insert timeline_events (diagnosis_created).
     e. open loop_cycles (diagnosis_id set, action_plan_id null) — or attach if re-diagnosing in an open
        cycle (step7 path).
     f. update startup_profiles.current_stage + updated_at.
8. Return the full DiagnosisResult + loop_cycle_id + riskiest_assumption_id + guardrail summary.
```

### 4.3 Card retrieval (LOCKED — cross-step decision)

```sql
SELECT id, title, card_type, stage, principle, diagnostic_rule,
       evidence_required, anti_pattern, suggested_actions, confidence
FROM knowledge_cards
WHERE card_type IN ('stage_definition','stage_gate','evidence_strength','warning_rule')
ORDER BY card_type, id;
```
- **All** matching cards are passed into the prompt (foundation 0.3: at ~50 cards, no retrieval scoring /
  vector search). With the seed mix (5 stage_definition + 5 stage_gate + 9 evidence_strength + 10
  warning_rule ≈ 29 cards), the corpus is comfortably small.
- **Excluded by design:** `interview_rule`, `saas_ops`, `action_template` — those feed step6/step7
  generation, not stage diagnosis. Keeping them out focuses the prompt and keeps the cached prefix stable.
- `source_notes` and `expert_review_status` are **not** sent to the model (provenance/IP — humans only).
- **Future:** when the library grows into the hundreds, add `pgvector` retrieval *behind this same filter*
  (foundation 0.3). The route's card-fetch is isolated (`getDiagnosisCards()`) so this swap won't touch the
  prompt or persistence.

### 4.4 Model output handling
The tool input is the **generated subset** of `DiagnosisResult`. The route:
1. zod-validates it (`DiagnosisOutputSchema`, which carries the numeric bounds + array-length rules the JSON
   schema can't),
2. guardrails it (§6),
3. wraps it with `id = gen_random_uuid()`, `startup_id` (verified), `created_at = now()` to form the
   persisted `DiagnosisResult`.

### 4.5 `loop_cycle` policy
On `reason='onboarding'` or `'manual_refresh'` → **open a new** `loop_cycle`. On `reason='evidence_update'`
(step7) → attach the new diagnosis to the founder's currently-open cycle if one exists, else open one. A
diagnosis is never created without a `loop_cycle`. `action_plan_id` stays `null` until step6.

### 4.6 `riskiest_assumption` → `Assumption.category` derivation
The model returns `riskiest_assumption` as free text. The route maps it to an `Assumption.category`
(`customer|problem|solution|channel|pricing|retention|other`) via a small deterministic keyword classifier
(e.g. "retain/churn/come back" → retention; "pay/price/willing to pay" → pricing; "reach/channel/acquire" →
channel; "want/use the solution" → solution; "problem/pain" → problem; "who/segment/ICP" → customer; else
other). If ambiguous, default `other`. (Kept deterministic to avoid a second model call; can be upgraded to
ask the model for the category as an extra schema field later — flagged §11.)

---

## 5. UI design

This step is an **API route**; it has **no screens of its own**. The UI states that wrap it live in step3
(`DiagnosisHandoff` — "Diagnosing your stage…") and step5 (the dashboard that renders the result). For
completeness, the states the route must support cleanly:

| Caller-visible state | Route behavior |
|---|---|
| **Loading** | Step3/step5 shows a "Diagnosing…" transition; route should respond within the deadline (§4 timeouts) or return `504`. |
| **Success** | Returns full `DiagnosisResult` + loop linkage; caller redirects to `/dashboard`. |
| **Degraded (extraction failed)** | Route still diagnoses from `raw_answers`; response includes a `degraded: true` flag so the dashboard can show "diagnosed from your raw answers". |
| **Error** | Typed `error` codes (§4.1) so the caller can show a retry CTA (`model_unavailable`/`model_timeout`) vs. a "finish onboarding" CTA (`onboarding_incomplete`). |
| **Guardrail-capped** | The `guardrail.applied` array is returned; the dashboard *may* surface "confidence adjusted because retention evidence is missing" (optional, builds trust). |

---

## 6. AI / prompt design (model, prompt, output schema, guardrails)

### 6.1 Model & call config
- **Model:** **Claude Opus** `claude-opus-4-8` (foundation 0.2: diagnosis = quality-critical, low volume →
  highest reasoning). $5 / $25 per MTok in/out.
- `thinking: { type: "adaptive" }`, `output_config: { effort: "high" }`.
- **Structured output:** tool `diagnose_startup` with `input_schema = diagnosis-output.schema.json`,
  `tool_choice: { type:"tool", name:"diagnose_startup" }`, `strict: true`. (Equivalently
  `output_config.format` json_schema — tool use is preferred so the model is forced into the structured
  verdict and nothing else.)
- **Prompt caching:** `cache_control: { type:"ephemeral" }` on the end of the KNOWLEDGE_CARDS block. The
  system prompt + card corpus are byte-identical across founders → cached; only FOUNDER_CONTEXT (after the
  breakpoint) varies. Keep the prefix byte-stable (no timestamps/UUIDs/unsorted serialization) or the cache
  silently misses. Verify via `usage.cache_read_input_tokens > 0`.
- **`max_tokens`:** ~1500 (the verdict is small; non-streaming is fine — well under the SDK timeout). 
- Full prompt text + injection format: see **`prompt.md`**.

### 6.2 Output schema
See **`diagnosis-output.schema.json`** — the **generated subset** of `DiagnosisResult`
(no id/startup_id/created_at) with `additionalProperties:false` everywhere. Numeric ranges are **not** in the
schema (unsupported by structured outputs); the **zod layer** `DiagnosisOutputSchema` enforces:
- `current_stage` ∈ the 5 Stage enums;
- `confidence` `number().min(0).max(1)`;
- `do_next`, `do_not_do_yet` `array(string().min(1)).min(2).max(5)`;
- text fields `string().min(1)`;
- `stage_scores` optional; each value `number().min(0).max(1)`; keys = exactly the 5 stages.

### 6.3 The guardrail layer (deterministic post-check) — cross-step decision

The LLM is the primary reasoner (foundation 0.3), but a **lightweight deterministic guardrail** runs after
validation and can **cap confidence** (and flag inconsistencies) so the system never presents weak evidence
as strong (foundation 0.9). It uses `structured_context.signals` (step3) + the model's `current_stage` /
`confidence` / `stage_scores`. It **never raises** confidence and **never changes the stage** silently — it
only caps and records. Concrete rules (tied to the evidence ladder, foundation 0.5):

| # | Rule | Condition | Action |
|---|---|---|---|
| G1 | **PMF needs retention/payment evidence** | `current_stage = product_market_fit` AND NOT (`signals.has_retention_evidence` OR `signals.has_paying_customers`) i.e. `overall_evidence_ceiling < 7` | Cap `confidence ≤ 0.4`; add note "PMF claimed without retention/payment evidence (ladder ≥7/8)". |
| G2 | **Scale needs repeatable economics** | `current_stage = transition_to_scale` AND `overall_evidence_ceiling < 9` (no strength-9 economics) | Cap `confidence ≤ 0.35`; note "Scale claimed without repeatable-economics evidence (ladder 9)". |
| G3 | **Problem-solution fit needs commitment** | `current_stage = problem_solution_fit` AND `overall_evidence_ceiling < 6` (no prototype-commitment+ evidence) | Cap `confidence ≤ 0.45`. |
| G4 | **Customer-problem fit needs interview/behavioral evidence** | `current_stage = customer_problem_fit` AND NOT `signals.has_interview_evidence` AND `overall_evidence_ceiling < 5` | Cap `confidence ≤ 0.45`. |
| G5 | **Building before validating** | `signals.builds_before_validation = true` AND `current_stage ∈ {problem_solution_fit, product_market_fit, transition_to_scale}` | Cap `confidence ≤ 0.4`; ensure `do_not_do_yet` warns against more building (if the model omitted it, the route does not fabricate content — it lowers confidence and flags). |
| G6 | **Overconfident on thin evidence** | `confidence ≥ 0.7` AND `overall_evidence_ceiling ≤ 3` (only opinions/anecdotes) | Cap `confidence ≤ 0.45`. |
| G7 | **stage_scores ↔ stage consistency** | `stage_scores` provided AND argmax(stage_scores) ≠ `current_stage` | Do not auto-flip the stage; cap `confidence ≤ 0.5` and record an inconsistency flag for eval review. |

Implementation notes:
- Rules apply in order; the **final** `confidence` is the min of all caps that fired (and the model's value).
- Each fired rule is recorded in `guardrail_applied` jsonb with `raw_confidence` and `final_confidence` (for
  transparency in the response and for the eval harness to measure how often the LLM overshoots).
- Guardrails are **caps only**, intentionally conservative. They encode the foundation's evidence gates as a
  safety net; the *nuanced* gate logic still lives in the cards + prompt. Thresholds are config constants so
  they can be tuned once real diagnoses are reviewed (§7 eval).
- Guardrails depend on `signals` being trustworthy → step3 recomputes `signals` deterministically from
  `evidence[]` (step3 §6) rather than trusting the extractor, which keeps this layer sound.

> IP note: all prompt/card wording is original (foundation 0.9). The guardrail is original logic over the
> public evidence-strength ladder; no third-party content is reproduced.

---

## 7. Acceptance criteria

1. `POST /api/diagnose` returns a `DiagnosisResult` that **matches the contract exactly** (all fields,
   correct types; `do_next`/`do_not_do_yet` non-empty; `confidence ∈ [0,1]`), and the persisted `diagnoses`
   row matches it (with server-assigned `id`/`startup_id`/`created_at`).
2. The route uses `claude-opus-4-8` with the `diagnose_startup` tool and validates output with zod; an
   injected invalid model output triggers exactly one repair, then `422`.
3. Card retrieval uses the **locked filter** (the four `card_type`s only, no vector search); the `card_ids`
   recorded on the diagnosis are exactly those passed to the model.
4. The guardrail caps confidence per §6: a fabricated "PMF, no retention" context yields
   `current_stage=product_market_fit` (if the model says so) but `confidence ≤ 0.4` with G1 recorded; a
   `builds_before_validation` context yields `confidence ≤ 0.4` with G5 recorded.
5. Persistence side effects all occur in one transaction: a `diagnoses` row, an `assumptions` row
   (`risk_level=high`, `status=untested`, linked from the diagnosis), a `timeline_events`
   (`diagnosis_created`) row, an **open** `loop_cycle` (`action_plan_id=null`), and
   `startup_profiles.current_stage` updated.
6. `startup_id` is always derived/verified from the session; a request with a foreign `startupId` is
   rejected `403`; no write ever trusts a client id.
7. The static prompt prefix is cached (`usage.cache_read_input_tokens > 0` on the 2nd+ diagnosis with the
   same card corpus).
8. Onboarding-incomplete → `409`; model unavailable/timeout → `502`/`504`; degraded extraction still yields
   a diagnosis from `raw_answers` with `degraded: true`.
9. Token/cost stays within the budget envelope (§ model/cost notes) on representative inputs.

---

## 8. Test plan

**Manual walkthrough (foundation 0.9 — the loop slice end to end):**
- Complete step3 onboarding for an early-stage startup (no evidence) → call `/api/diagnose` → expect
  `idea_verification` or low-confidence `customer_problem_fit`, confidence < 0.5, a sensible riskiest
  assumption, and `do_not_do_yet` warning against building. Verify all four side-effect rows in Supabase.
- Complete onboarding for a "PMF" startup with strong cohort/payment evidence → expect
  `product_market_fit` with higher confidence and **no** guardrail cap; verify `stage_scores` peak matches.
- Craft a "build-heavy, no validation" startup → expect a late stage *attempted* by the model but
  guardrail G5/G1 capping confidence; verify `guardrail_applied`.

**Automated:**
- **Unit (zod):** `DiagnosisOutputSchema` accepts a valid verdict; rejects bad enum, missing field,
  1-item `do_next`, `confidence=1.4`, wrong `stage_scores` keys.
- **Unit (guardrail):** table-driven tests for G1–G7 — each rule fires on its condition and is a no-op
  otherwise; combined caps take the min; `raw`/`final` confidence recorded.
- **Unit (retrieval):** the SQL/filter returns only the four card types, sorted stably.
- **Unit (assumption classifier):** §4.6 mappings on fixture statements.
- **Integration (mocked Anthropic):** full pipeline with a stubbed tool_use response → all five
  side-effects persisted in one transaction; stub an invalid response → one repair → still valid; force the
  repair to also fail → `422` and **no** partial writes.
- **Integration (RLS/ownership):** founder A diagnosing with founder B's `startupId` → `403`; service-role
  writes scoped to the verified id only.
- **Integration (caching):** two diagnoses with the same card corpus → second shows
  `cache_read_input_tokens > 0`.
- **Contract test:** assert the persisted `diagnoses` row deserializes into the `DiagnosisResult` zod schema
  (the *full* contract, with id/startup_id/created_at) — guards against drift from `contracts.json`.

**Evaluation harness (sanity-check diagnosis quality before trusting it) — §9 expands the why:**
- Build a **golden set of 15–25 labeled founder profiles** (synthetic +, ideally, a few real ones from the
  blueprint's "test with 10–20 founders" step), each with an **expert-assigned expected stage** and a
  rough expected confidence band, spanning all five stages and the known anti-patterns (compliments-not-
  commitment, building-before-validating, churn-ignored, ICP-churn).
- **Metrics:**
  - **Stage accuracy** (exact match) and **off-by-one rate** (adjacent stage — less bad than a 2-stage
    miss). Target an honest baseline (e.g. ≥70% exact, ≥90% within one stage) before "trusting" it.
  - **Direction-of-error:** does the model over-stage (claim later than evidence supports)? Track how often
    `raw_confidence` was capped by a guardrail — high cap-rate means the prompt/cards under-penalize weak
    evidence and should be tightened.
  - **Confidence calibration (light):** are low-evidence profiles getting low confidence? Bucket by
    `overall_evidence_ceiling` and check confidence trends up with evidence strength.
  - **Determinism/variance:** run each profile 3× (effort:high) and check the stage is stable (flag
    profiles where the stage flips between runs — those need clearer cards).
- **Pass bar before relying on it in product:** stage accuracy + within-one-stage targets met, no
  systematic over-staging, and guardrails firing only where they should (no false caps on genuinely-PMF
  profiles). Re-run the harness whenever `prompt.md`, the cards (step2), or the guardrail thresholds change.
- Run as a script (Batches API can halve cost for the eval set) that writes a small report
  (confusion matrix over the 5 stages + cap-rate + flips).

---

## 9. Risks & edge cases

- **Over-staging (the central risk):** founders describe building/compliments and the model promotes them.
  Mitigated by (a) conservative cards + prompt, (b) the deterministic guardrail caps (G1–G7), (c) the
  `signals` recompute in step3, (d) the eval harness measuring direction-of-error. This is *why* the
  guardrail exists.
- **Garbage / adversarial context:** empty-ish or nonsensical answers → model still must return a valid
  verdict; expect `idea_verification` + low confidence. Validation guarantees a well-formed result; the
  dashboard can prompt the founder to add detail.
- **Extraction failed (degraded):** diagnose from `raw_answers`; flag `degraded:true`. Quality is lower but
  the founder is never blocked.
- **Model JSON-escaping quirks:** parse tool input via the SDK's parsed `input` object — never string-match
  serialized JSON (Opus 4.x may escape Unicode/slashes differently).
- **Anthropic 429/5xx/timeout:** SDK auto-retries (exp backoff) 429/5xx; set a request `timeout` (~30–45s)
  and one manual retry on overloaded; exceeding the deadline → `504`. Never silently hang the onboarding
  handoff.
- **Cache miss (cost creep):** a non-byte-stable prefix (e.g. cards reordered per request, a timestamp in
  the system prompt) silently disables caching. Sort cards deterministically; keep the prefix frozen; assert
  `cache_read_input_tokens` in tests.
- **Partial persist after a paid call:** persist `diagnoses` first; on a dependent-write failure return the
  diagnosis with `partial_persist` and reconcile — don't throw away a paid verdict.
- **Stage flips between runs:** non-determinism on borderline profiles → caught by the eval variance check;
  fix by sharpening the relevant `stage_gate` cards (step2), not by lowering temperature (sampling params are
  removed on Opus 4.8).
- **Schema drift vs. `contracts.json`:** the contract test (full `DiagnosisResult` round-trip) guards this;
  the model schema is intentionally the subset and documented as such.
- **Guardrail false caps:** thresholds too aggressive could cap a genuinely-PMF startup. Thresholds are
  config constants validated by the eval golden set (no false caps on PMF labels is a pass-bar item).
- **Cost spikes:** large card corpus growth → revisit caching and, eventually, `pgvector` retrieval behind
  the same filter (foundation 0.3).

---

## Model / token / cost notes (cross-step budget)

- **Model:** `claude-opus-4-8`, $5 / 1M input, $25 / 1M output.
- **Token estimate per diagnosis (representative):**
  - Cards block (≈29 cards × ~120 tokens) ≈ **3,500** input tokens — **cached** after the first call.
  - System prompt ≈ **600** input — **cached**.
  - Founder context (the `structured_context` serialization) ≈ **700–1,200** input — **not** cached (varies).
  - Output verdict ≈ **400–600** output tokens. Adaptive thinking adds some hidden thinking tokens (billed as
    output) — budget ~**800–1,200** output total at effort:high.
- **Cost per diagnosis:**
  - **First** call (cold cache): ~5,000 input + ~1,000 output ≈ `5,000×$5/1e6 + 1,000×$25/1e6` ≈
    **$0.025 + $0.025 = ~$0.05**.
  - **Subsequent** calls (warm cache, ~90% read discount on the ~4,100 cached prefix): the cached portion
    bills at ~0.1× → effective input ≈ `~410 (cached@0.1) + ~1,000 (fresh) = ~1,410 eq.` →
    ~`1,410×$5/1e6 + 1,000×$25/1e6` ≈ **$0.007 + $0.025 ≈ ~$0.03** per diagnosis.
  - Low volume (one per onboarding + occasional refresh/evidence loop) → **cents per founder per loop**;
    well within an MVP budget. Caching matters most as the card library grows.
- **Eval harness cost:** 20 profiles × 3 runs ≈ 60 calls ≈ **$1.5–$3** total per full eval (halve with the
  Batches API). Cheap enough to re-run on every prompt/card/threshold change.
- **Latency:** ~3–8s at effort:high (adaptive thinking). Non-streaming is fine (small output); set a 30–45s
  timeout. The onboarding handoff shows a "Diagnosing…" state during this window (step3/step5).

---

## 10. Effort & sub-task sequencing

1. Confirm step2 seed exists (cards of the four diagnosis types) and step3 writes `structured_context`
   (import `StructuredContextSchema`).
2. Author `DiagnosisOutputSchema` (zod) mirroring `diagnosis-output.schema.json` **plus** the numeric/array
   bounds the JSON schema can't carry.
3. Implement `getDiagnosisCards()` (locked filter, stable sort) and the prompt builder (`prompt.md`):
   system + cards (cache_control) + founder context + output instruction + tool registration.
4. Implement the Opus call (adaptive thinking, effort:high, tool_choice forced) + tool-input parse + one
   repair retry; timeout + retry/backoff handling.
5. Implement the **guardrail** module (G1–G7 as pure functions over signals + output; min-cap; record fired
   rules + raw/final confidence). Config thresholds in one constants file.
6. Implement the assumption-category classifier (§4.6).
7. Implement persistence as a transaction (diagnoses → assumptions → timeline_events → loop_cycle →
   startup_profiles), with the "persist diagnosis first / partial_persist" safeguard.
8. Wire the route handler: auth + ownership, 409/422/502/504 handling, response envelope, `degraded` flag.
9. Tests (§8): zod, guardrail table tests, retrieval, classifier, mocked-Anthropic integration, RLS,
   caching, contract round-trip.
10. Build the **eval harness** (golden set + confusion matrix + cap-rate + variance) and run the pass-bar
    check before declaring the route trustworthy.

---

## 11. Open questions / decisions to confirm

- **[Cross-step, with step3] `structured_context` shape** is defined in **step3 §4.4** and imported here.
  This route consumes those exact fields (esp. `signals` and `evidence[].strength`). If the diagnosis needs
  more, add it to step3's schema — do not fork. **Reconcile both plans.**
- **[Cross-step decision — surfaced to orchestrator] Card-retrieval filter:**
  `card_type IN ('stage_definition','stage_gate','evidence_strength','warning_rule')`, all cards, no vector,
  stable sort. Confirm this matches what step2 seeds and any other consumer's expectation.
- **[Cross-step decision — surfaced] Guardrail rules G1–G7** (§6.3) and their thresholds. These are
  conservative caps tied to the evidence ladder; thresholds are config constants to tune against the eval
  golden set. Confirm the rule set and initial thresholds with whoever owns diagnosis quality.
- **[Cross-step decision — surfaced] Model/token/cost budget:** `claude-opus-4-8`, adaptive thinking,
  effort:high, `max_tokens≈1500`, cache_control on the card corpus; ~$0.03–$0.05 per diagnosis. Confirm the
  budget and the effort level (drop to `medium` if cost-sensitive; quality is the priority for the core).
- **[Step1] Columns to add to `diagnoses`:** `onboarding_response_id`, `model`, `prompt_version`,
  `card_ids`, `guardrail_applied`, `raw_confidence`, `usage`, `riskiest_assumption_id`. Confirm step1
  includes these (or store the extras in a side `diagnosis_meta` table).
- **[Step1] `do_next`/`do_not_do_yet`/`stage_scores` column types:** `text[]` vs `jsonb`. Recommend `jsonb`
  for `stage_scores` and `text[]` (or `jsonb`) for the two lists; confirm with step1.
- **[Step6/step7] `loop_cycle` re-diagnosis policy** (§4.5): on `reason='evidence_update'`, attach to the
  open cycle vs. open a new one. Confirm with step7 (evidence review) which reuses this pipeline.
- **Assumption category derivation (§4.6):** deterministic keyword classifier now; optionally add a
  `riskiest_assumption_category` field to the model output schema later to let the model classify. Confirm
  whether to keep it deterministic for the MVP.
- **Idempotency:** whether to honor an `Idempotency-Key` header to dedupe accidental double diagnoses.
  Recommend yes (cheap insurance); confirm.
