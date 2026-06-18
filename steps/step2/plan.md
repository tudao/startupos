# Step 2 — Seed the first 50 original knowledge cards

> Conforms to `steps/step0-foundation/foundation.md` (§0.3 diagnosis, §0.4 schema, §0.5 stages,
> §0.6 KnowledgeCard contract) and `contracts.json`. Artifacts in this folder:
> **`knowledge-card.schema.json`** (JSON schema for one card), **`seed-cards-sample.json`**
> (16 fully-written original sample cards, ≥2 per type), this **`plan.md`**. Deviations flagged in §11.

---

## 1. Objective & scope

**Objective.** Author the first **50 original-language knowledge cards** and load them idempotently into
the `knowledge_cards` table built in step1, so step4's diagnosis (and steps 5/6) have a knowledge base to
reason over. Every card is written in our own words; no source-book text, diagrams, exercises, or its
20-step flowchart is reproduced. `source_notes` carries short provenance only.

**The 50-card breakdown (fixed totals):**

| `card_type` | Count | Purpose | Consumed by |
|---|---:|---|---|
| `stage_definition` | 5 | What each of the 5 stages means | step4 diagnosis |
| `stage_gate` | 5 | When to advance from one stage to the next | step4 diagnosis |
| `evidence_strength` | 9 | The 1–9 evidence ladder, one card per rung | step4 diagnosis |
| `interview_rule` | 10 | How to run trustworthy customer interviews | steps 5/6 (guidance, action plans) |
| `warning_rule` | 10 | Common false-positives / dangerous mistakes | step4 diagnosis (guardrails) |
| `saas_ops` | 6 | SaaS setup/operating hygiene (registry, metrics) | steps 5/6 + registry |
| `action_template` | 5 | Reusable action-plan blueprints | step6 action generator |
| **Total** | **50** | | |

**In scope**
- The JSON schema for one card (`knowledge-card.schema.json`) matching the contract + a seed `slug`.
- A high-quality representative **sample of 16 cards** (≥2 per type) establishing the authoring pattern.
- The authoring rubric / quality bar, the per-type breakdown, the load/seed mechanism, and the
  step4 consumption contract.
- A checklist to complete all 50 cards.

**Explicitly NOT in scope**
- The `knowledge_cards` table DDL/RLS — owned by step1 (this step only inserts rows).
- The diagnosis prompt and retrieval code — owned by step4 (this step defines what it will read).
- Vector search / embeddings — out per foundation §0.3 (≈50 cards → filter, no pgvector).
- Expert review — cards ship `expert_review_status: "unreviewed"`; SME sign-off is a later pass.

---

## 2. Dependencies & unblocks

**Requires first**
- **step1** — the `knowledge_cards` table with its UNIQUE `slug` (the idempotent UPSERT key), plus the
  `(card_type, stage)` index and `SELECT`-to-authenticated RLS.
- Foundation §0.5 (stage ids + the 1–9 evidence ladder) and §0.6 (KnowledgeCard contract).

**Unblocks**
- **step4 diagnosis** — retrieves `stage_definition`, `stage_gate`, `evidence_strength`, `warning_rule`
  cards into the Opus prompt. Without seeded cards the diagnosis has no rubric to reason over.
- **step5 dashboard / step6 action generator** — consume `interview_rule`, `saas_ops`,
  `action_template` cards for guidance and plan blueprints.

---

## 3. Database design

This step writes rows; it adds no schema. Relevant `knowledge_cards` shape (from step1 `schema.sql`):

- `id uuid` (DB-generated — omitted in seed files), `slug text UNIQUE` (the seed key),
  `title`, `card_type` (CHECK = 7 types), `stage` (CHECK = 5 stages or NULL), `principle`,
  `diagnostic_rule`, `evidence_required text[]`, `anti_pattern`, `suggested_actions text[]`,
  `source_notes`, `confidence` (low/medium/high), `expert_review_status`
  (unreviewed/reviewed/approved/disputed), `created_at`, `updated_at`.
- Index `(card_type, stage)` is the exact filter step4 uses.

**Why `slug` is the seam.** The loader does `INSERT ... ON CONFLICT (slug) DO UPDATE`, so re-running the
seed is safe and editing a card re-applies cleanly. Slugs are stable kebab-case keys and must never
change once shipped (convention: `<type-prefix>-<short-name>`, e.g. `stagedef-product-market-fit`,
`evidence-rung-7-payment-or-signed-intent`).

---

## 4. API / server design (the loader)

No founder-facing API. A one-shot **seed loader** (run at setup / in CI, never from the client):

1. Read the card JSON array(s) (start from `seed-cards-sample.json`; the full set is added to the same
   shape, ideally split per type, e.g. `cards/stage-definition.json`, … or one `seed-cards.json`).
2. **Validate every element** against `knowledge-card.schema.json` (Ajv in Node, or the shared zod
   mirror). Reject the whole batch on any failure — never load partial/invalid cards.
3. Assert the **per-type counts** equal the breakdown in §1 (5/5/9/10/10/6/5 = 50) and that all `slug`s
   are unique. Fail loudly otherwise.
4. UPSERT with the **service-role key** (RLS has no write policy for clients): for each card,
   `insert into knowledge_cards (...) values (...) on conflict (slug) do update set ...` (omit `id` so
   the DB generates it on first insert and preserves it on update).
5. Print a summary (inserted vs updated, totals by type).

Two acceptable mechanics: a Node/TS script using supabase-js with the service key, **or** a generated
`supabase/seed.sql` of `INSERT ... ON CONFLICT` statements applied via `supabase db reset`/`psql`.
Prefer the Node loader because it can run the JSON-schema validation and count assertions first.

> **Open seam (see §11):** the same loader is the natural home for the 11 `diagnosis_questions` rows
> (foundation §0.7), since the slug-based UPSERT machinery is identical.

---

## 5. UI design

No UI. (An internal admin view to browse/edit cards is a possible later nicety, out of scope here.)
The only consumer surface is the step4 prompt and step5/6 guidance — see §6.

---

## 6. AI / prompt design — how step4 consumes the cards

This is a content step, but the cards exist to be read by an LLM, so the consumption contract is fixed
here (step4 implements it):

- **Retrieval (no vector search at 50 cards, per §0.3).** Step4 loads
  `SELECT * FROM knowledge_cards WHERE card_type IN
  ('stage_definition','stage_gate','evidence_strength','warning_rule')` — 4 of the 7 types — and passes
  them all into the Claude **Opus** diagnostician prompt. The `(card_type, stage)` index serves this.
- **The other 3 types** (`interview_rule`, `saas_ops`, `action_template`) are NOT used for the stage
  decision; they feed step5 (guidance) and step6 (action-plan generation). Keeping them out of the
  diagnosis prompt keeps it focused and within budget.
- **How a card is used in-prompt.** `principle` gives the model the concept; `diagnostic_rule` is the
  applied heuristic it should follow; `evidence_required` and the rung references let it judge evidence
  strength; `anti_pattern` powers the guardrails (e.g. the `warning-pmf-claim-without-retention` card
  tells the model to cap confidence when a PMF claim lacks rung-8 retention). The model returns the
  `DiagnosisResult` contract via tool use / JSON schema and is validated with zod (§0.3).
- **Authoring implication:** `diagnostic_rule` must be written as something a model can act on
  (IF/THEN-style, referencing the evidence ladder), not as prose for a human reader. The sample cards
  follow this deliberately.

---

## 7. Acceptance criteria

1. All **50** cards exist with the exact per-type counts 5/5/9/10/10/6/5.
2. Every card validates against `knowledge-card.schema.json` (all required fields, enums in range,
   array/length limits, kebab-case slug). The loader rejects any batch that fails.
3. **Coverage:** the 5 `stage_definition` cards map 1:1 to the 5 stages; the 5 `stage_gate` cards cover
   the transitions between consecutive stages; the 9 `evidence_strength` cards map 1:1 to ladder rungs 1–9.
4. All `slug`s are unique and stable; re-running the loader updates in place and creates **no duplicates**
   (idempotency verified by running it twice and comparing row counts).
5. **Originality:** no card reproduces source-book wording, diagrams, exercises, or the 20-step flowchart;
   `source_notes` are short provenance only (≤300 chars). A spot-check finds only original phrasing.
6. The diagnosis-relevant subset
   (`stage_definition` 5 + `stage_gate` 5 + `evidence_strength` 9 + `warning_rule` 10 = **29** cards) is
   retrievable by the step4 filter and reads cleanly into the prompt.
7. `confidence` and `expert_review_status` are set on every card (cards ship `unreviewed`).
8. The `seed-cards-sample.json` in this folder contains ≥2 fully-written cards for **each** of the 7
   types (≥14) and itself passes (2)–(5). *(Met: 16 cards — 3/2/3/2/2/2/2.)*

---

## 8. Test plan

**Automated**
- **Schema validation:** run Ajv (or the zod mirror) over the full card array; expect zero errors.
  (Already done for the sample: 16/16 pass, see the validation note below.)
- **Count + uniqueness assertions:** assert per-type counts = 5/5/9/10/10/6/5, total = 50, all slugs
  unique, stage_definition stages = the 5 stage ids, evidence_strength rungs = 1..9.
- **Idempotency:** run the loader twice against a fresh DB; assert `count(*) = 50` both times and that
  `id`s are unchanged on the second run.
- **Retrieval smoke test:** run the step4 filter query and assert it returns the 29 diagnosis cards
  (5 stage_definition + 5 stage_gate + 9 evidence_strength + 10 warning_rule).

**Manual**
- Read each card for: original wording, a `diagnostic_rule` a model could act on, a concrete
  `anti_pattern`, and `evidence_required` tied to the ladder. Reject vague or solution-pitch language.
- Originality pass: skim for any phrasing that echoes the source book; rewrite if in doubt.

**Validation status of the shipped sample:** `seed-cards-sample.json` was validated against
`knowledge-card.schema.json` — 16 cards, counts 3/2/3/2/2/2/2, unique slugs, all enums and length limits
satisfied, no extra keys, no errors.

**Definition of done:** acceptance criteria 1–8 pass; the full 50 load idempotently and the step4
retrieval query returns the expected diagnosis subset.

---

## 9. Risks & edge cases

- **IP / originality (highest risk).** `interview_rule` and `warning_rule` cards are closest to
  well-known customer-development material and carry the most paraphrase risk. Mitigation: write from
  the underlying generic principle, never with the source open; keep `source_notes` to short provenance;
  run the originality pass in §8. (The sample interview/warning cards were written this way.)
- **Diagnostic rules that don't help the model.** A rule written as human prose ("interviews are
  important") gives the LLM nothing to apply. Mitigation: enforce IF/THEN-style, ladder-referencing
  rules via review; the sample sets the bar.
- **Stage mis-tagging.** A card tagged to the wrong `stage` skews retrieval. Mitigation: the coverage
  assertion in §7(3) plus review; use `null` only for genuinely cross-stage cards (most
  `evidence_strength`, generic `interview_rule`).
- **Over-broad principles.** Cards that say everything say nothing. Keep each card to one principle, one
  rule, one anti-pattern. Length caps in the schema discourage sprawl.
- **Card/prompt drift.** If step4 changes which fields it reads, the authoring guidance must follow.
  Mitigation: §6 is the single source of the consumption contract; update it and the cards together.
- **Loader runs with the wrong key.** Loading with the anon key silently fails RLS (no write policy).
  Mitigation: the loader asserts `SUPABASE_SERVICE_ROLE_KEY` is present and refuses to run without it.

---

## 10. Effort & sub-task sequencing — checklist to complete all 50

> Use `seed-cards-sample.json` as the pattern. Author the remaining cards in the same shape, then run
> the loader. Boxes track the full 50; the sample already supplies the bracketed ones.

**Authoring (per the rubric in §10a)**
1. [ ] `stage_definition` ×5 — one per stage:
   `idea_verification` [✓], `customer_problem_fit` [✓], `problem_solution_fit` [ ],
   `product_market_fit` [✓], `transition_to_scale` [ ].
2. [ ] `stage_gate` ×5 — one per transition:
   idea→problem [✓], problem→solution [ ], solution→pmf [✓], pmf→scale [ ], plus one regression/
   "when to step back" gate [ ]. *(5 cards; map to the 4 forward transitions + 1 regression.)*
3. [ ] `evidence_strength` ×9 — one per rung 1–9:
   1 opinion [✓], 2 founder_intuition [ ], 3 anecdote [ ], 4 interview_pattern [ ],
   5 behavioral_signal [ ], 6 prototype_commitment [ ], 7 payment_or_signed_intent [✓],
   8 retention_or_usage_cohort [✓], 9 repeatable_economics [ ].
4. [ ] `interview_rule` ×10 — e.g. ask about past behavior [✓], don't lead/pitch [✓], seek
   disconfirmation, talk to the right segment, get specifics & costs, watch for politeness,
   ask about current workarounds, end with a real commitment ask, take notes verbatim, sample enough
   people before concluding. (Author 8 more to reach 10.)
5. [ ] `warning_rule` ×10 — e.g. building before validation [✓], PMF claim without retention [✓],
   vanity metrics, leading questions counted as proof, scaling before retention, premature hiring,
   feature creep before fit, treating one big customer as a market, ignoring churn, raising on a launch
   spike. (Author 8 more.)
6. [ ] `saas_ops` ×6 — e.g. account/MFA registry [✓], instrument the core action [✓], track renewals &
   spend, basic security hygiene, lightweight onboarding/activation, simple support loop. (Author 4 more.)
7. [ ] `action_template` ×5 — e.g. problem-interview sprint [✓], smallest solution test [✓], landing-
   page demand test, retention/cohort check, pricing/willingness-to-pay probe. (Author 3 more.)

**Loading & verification**
8. [ ] Consolidate authored cards into the seed source (one file or per-type files, same shape).
9. [ ] Run the loader: validate vs schema → assert counts (5/5/9/10/10/6/5 = 50) → assert unique slugs →
       UPSERT with the service-role key.
10. [ ] Run the loader a second time; confirm 50 rows, unchanged `id`s (idempotency).
11. [ ] Run the step4 retrieval query; confirm 29 diagnosis cards returned.
12. [ ] Originality pass over all 50; rewrite anything that echoes the source.
13. [ ] (Decide per §11) seed the 11 `diagnosis_questions` via the same loader.

### 10a. Authoring rubric / quality bar (every card must pass)

- **Original wording.** Written from the generic principle in our own words. No source-book text,
  diagrams, exercises, or its 20-step flowchart. `source_notes` ≤300 chars, provenance only.
- **One of each.** Exactly one core `principle`, one `diagnostic_rule`, one `anti_pattern` per card.
- **Actionable diagnostic_rule.** Phrased so the LLM can apply it (IF/THEN, references the 1–9 ladder
  or a stage). Not human-prose exposition.
- **Concrete evidence.** `evidence_required` names real, observable evidence and cites ladder rungs
  where relevant. `suggested_actions` are doable this week, not platitudes.
- **Correct tagging.** `card_type` matches the breakdown; `stage` is the right stage or `null` for
  genuinely cross-stage cards.
- **Honest confidence.** `confidence` reflects how settled the guidance is; ship `expert_review_status:
  "unreviewed"` unless an SME approved it.
- **Validates.** Passes `knowledge-card.schema.json` (required fields, enums, lengths, kebab-case slug,
  no extra keys).

---

## 11. Open questions / decisions to confirm

1. **Who seeds the 11 `diagnosis_questions`?** Foundation §0.7 defines them but neither step is
   explicitly tasked with inserting the rows. **Proposed:** this step's loader does it (same slug-based
   UPSERT). Step1 §11 flags the same seam — orchestrator should confirm one owner. *(Defaulting to:
   step2 loader.)*
2. **`stage_gate` count vs transitions.** There are only 4 forward transitions among 5 stages but the
   breakdown fixes **5** gate cards. **Proposed:** 4 forward-transition gates + 1 "when to step back /
   regress a stage" gate (handles false-positive advances). Confirm, or reallocate the 5th gate.
3. **Where the full card source lives.** One `seed-cards.json` vs per-type files under `cards/`. Either
   works with the loader; flag the preferred convention so step4's retrieval/test fixtures point at the
   right path. *(Defaulting to: per-type files for reviewability, concatenated by the loader.)*
4. **Loader mechanism.** Node/TS + supabase-js (recommended: can validate + assert counts) vs generated
   `supabase/seed.sql`. Confirm which the repo standardizes on so CI wiring is consistent with step1.
5. **`expert_review_status` policy.** All seed cards ship `unreviewed`. Confirm whether an SME pass to
   promote high-value cards to `reviewed`/`approved` is required before the first loop is considered
   "done", or whether `unreviewed` is acceptable for the MVP.
6. **Deviation note:** added a seed-only `slug` field to the KnowledgeCard shape (not in the foundation
   contract, which is runtime TS). It is additive, never sent to the client, and exists solely for
   idempotent seeding. Confirm acceptable (it is also the step1↔step2 seam).
