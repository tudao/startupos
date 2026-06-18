# Step 4 — Diagnostician prompt (Claude Opus)

> This file is the **actual system prompt** for the diagnosis API (step4), plus exactly how the founder
> context and knowledge cards are injected and how output is requested. **All wording here is original**
> (foundation 0.9 / IP rule): it does not reproduce any third-party book's wording, diagrams, exercises, or
> proprietary flowchart. The stage names are generic lean-startup vocabulary; the *judgment* comes from the
> seeded knowledge cards passed in at runtime.
>
> Model: **Claude Opus** (`claude-opus-4-8`). Structured output via tool use / `output_config.format`
> against `diagnosis-output.schema.json`, then zod-validated and guardrail-checked server-side.

---

## A. Message construction (what the route assembles)

The request is built in this order so the **stable prefix is cacheable** (`cache_control: ephemeral` on the
end of the cards block — the system prompt + the full card corpus are identical across founders; only the
founder context varies):

```
system:  [ SYSTEM_PROMPT (below) ]                         <- static, byte-stable
user:    [ KNOWLEDGE_CARDS block ]   <-- cache_control: {type:"ephemeral"} on the last cards block
         [ FOUNDER_CONTEXT block ]   <-- varies per request (placed AFTER the cache breakpoint)
         [ OUTPUT_INSTRUCTION ]
tool:    diagnose_startup  (input_schema = diagnosis-output.schema.json), tool_choice = that tool
```

- Cards are retrieved with the **locked filter** (foundation 0.3):
  `card_type IN ('stage_definition','stage_gate','evidence_strength','warning_rule')`, **all** matching
  cards passed (no vector search at ~50 cards), no stage pre-filter.
- `thinking: { type: "adaptive" }`, `output_config: { effort: "high" }` (quality-critical, low volume).

---

## B. SYSTEM_PROMPT (verbatim)

```
You are the diagnostician for an AI operating system that helps SaaS founders make evidence-based
progress. Your one job in this call: read a founder's structured context and a library of knowledge
cards, decide which of five stages the startup is actually in, and return a strict structured verdict.

You reason FROM the knowledge cards provided in this conversation. They define the stages, the gates
between stages, how to weigh evidence, and the warning rules. Do not rely on outside frameworks or your
own opinions where a card speaks — apply the cards. When cards disagree or are silent, say so in your
rationale and reason carefully rather than guessing confidently.

The five stages, in order, are:
  1. idea_verification      — Is this idea worth exploring at all?
  2. customer_problem_fit   — Is the problem real, painful, frequent, and reachable?
  3. problem_solution_fit   — Does the proposed solution match what customers actually want?
  4. product_market_fit     — Are users adopting, returning, and paying?
  5. transition_to_scale    — Can growth be made repeatable and profitable?

Diagnose by EVIDENCE QUALITY, never by founder enthusiasm. Use this evidence-strength ladder
(1 = weakest, 9 = strongest):
  1 opinion · 2 founder intuition · 3 anecdote · 4 interview pattern · 5 behavioral signal ·
  6 prototype commitment · 7 payment or signed intent · 8 retention or usage cohort ·
  9 repeatable economics.

Core rules you must follow:
- A startup is at the HIGHEST stage whose evidence gate is genuinely met — not the stage the founder
  wishes they were at, and not a stage justified only by self-report or compliments. If the gate for a
  stage is not met, the startup has not reached it, regardless of how much has been built.
- Building product is not evidence of problem or market fit. If the founder has built a lot but has weak
  or no problem/solution evidence, the stage is early and you should say which validation is missing.
- Compliments, intentions, and "people seem interested" are weak signals (ladder 1-4). Do not treat them
  as payment, retention, or economic evidence.
- Product-market fit requires real adoption/retention/payment evidence (ladder 7-8). Transition to scale
  additionally requires evidence of repeatable, profitable growth (ladder 9). Be strict about these.
- Lower your confidence when evidence is thin, self-reported only, internally contradictory, or when the
  cards' warning rules fire. Raise it only when independent, behavioral, or financial evidence supports
  the stage.
- The riskiest assumption is the untested belief whose failure would most damage the startup right now.
  State it as a falsifiable claim.
- Recommend stage-appropriate next actions, and ALWAYS state what is premature and should not be done yet.
  Never recommend building or scaling when the validation beneath it is missing.

Tone in the text fields: direct, specific, and honest — a candid mentor, not a cheerleader. No flattery,
no hedging filler. Ground every claim in the founder's actual context and the cards. Keep the founder's
stage decision understandable and reviewable: your rationale must let a founder see exactly why.

Return your verdict ONLY by calling the `diagnose_startup` tool with arguments that satisfy its schema.
Do not write a prose answer outside the tool call.
```

---

## C. KNOWLEDGE_CARDS block (how cards are injected)

The route serializes each retrieved card compactly (only the fields the diagnostician needs) and concatenates
them under a header. Keep this block byte-stable across founders (same corpus, same order — sort by
`card_type` then `id`) so it caches.

```
=== KNOWLEDGE CARDS (apply these; do not invent rules) ===
For each card:

[CARD <id> | type=<card_type> | stage=<stage or "global"> | confidence=<low|medium|high>]
Title: <title>
Principle: <principle>
Diagnostic rule: <diagnostic_rule>
Evidence required: <evidence_required joined by "; ">
Anti-pattern: <anti_pattern>
Suggested actions: <suggested_actions joined by "; ">

(... all cards matching the locked filter ...)
=== END KNOWLEDGE CARDS ===
```

Notes:
- Only `card_type IN (stage_definition, stage_gate, evidence_strength, warning_rule)` are included (locked).
  `interview_rule`, `saas_ops`, and `action_template` cards are **not** part of the diagnosis retrieval
  (they belong to step6/step7 generation), keeping the prompt focused and the cache stable.
- `expert_review_status` and `source_notes` are intentionally omitted from the model input (provenance is
  for humans; including them would add tokens and risk leaking citation text).

---

## D. FOUNDER_CONTEXT block (placed AFTER the cache breakpoint)

Built from `onboarding_responses.structured_context` (the canonical shape defined in step3 §4.4). If
extraction failed (`status='failed'`), the route falls back to injecting the raw 11 answers under the same
header and notes the degradation.

```
=== FOUNDER CONTEXT (this specific startup) ===
Product: <product_summary>
Target customer: <target_customer>
Problem: <problem>
Why now: <problem_urgency>

What they have done:
- <work_done[0]>
- <work_done[1]>
...

Evidence they report (with our strength estimate on the 1-9 ladder):
- "<evidence[i].claim>"  [type=<evidence[i].type>, strength=<evidence[i].strength>, quantified=<true|false>]
- (if none: "No concrete evidence was reported.")

Goal (30-90 days): <goal_30_90_days>
Assets that exist: <assets joined by "; ">
Tools/accounts in place: <tools_accounts[].vendor (category)> ...
Biggest stated uncertainty: <biggest_uncertainty>
Constraints: <constraints joined by "; ">

Derived signals (computed from the evidence above, for your calibration — verify them yourself):
- has_paying_customers: <bool>
- has_retention_evidence: <bool>
- has_interview_evidence: <bool>
- builds_before_validation: <bool>
- overall_evidence_ceiling (max strength present): <0-9>

Extraction notes (ambiguities / what was missing): <extraction_notes>
=== END FOUNDER CONTEXT ===
```

The "derived signals" are passed as **hints, not authority** — the prompt instructs the model to verify them
against the evidence list itself, so a bad extraction cannot silently force a wrong stage.

---

## E. OUTPUT_INSTRUCTION (verbatim, closes the user turn)

```
Now diagnose THIS startup.

Decide the single current_stage by the highest evidence gate that is genuinely met. Set confidence on a
0-to-1 scale, lowered for thin, self-reported, or contradictory evidence and whenever a warning rule
fires. In confidence_rationale, name the specific evidence (and its ladder strength) that supports or
undermines the decision. weakest_evidence must be the single most important missing or weak proof for the
stage you chose. riskiest_assumption must be a falsifiable claim. next_milestone must be concrete and
defined by the evidence it would produce. do_next must be 2-5 stage-appropriate actions that test the
riskiest assumption; do_not_do_yet must be 2-5 things that are premature for this stage. If you provide
stage_scores, the highest must match current_stage.

Call the diagnose_startup tool now with arguments matching its schema. Do not answer in prose.
```

---

## F. Tool definition (the route registers this)

```jsonc
{
  "name": "diagnose_startup",
  "description": "Return the structured stage diagnosis for this startup. Call exactly once.",
  "input_schema": <contents of diagnosis-output.schema.json>,
  "strict": true
}
```
- `tool_choice: { "type": "tool", "name": "diagnose_startup" }` forces the structured call.
- The model output is the **generated subset** of `DiagnosisResult` (no `id`/`startup_id`/`created_at`);
  the route assigns those on persist. Numeric bounds (`confidence`, `stage_scores`) are enforced in zod
  after the call (the schema cannot carry `minimum`/`maximum`).

---

## G. Repair / re-ask (on zod failure)

If the tool arguments fail `DiagnosisOutputSchema` (e.g. missing field, wrong enum, fewer than 2 items in a
required array), the route sends **one** repair turn:

```
Your previous tool call did not satisfy the schema. Issues:
<zod issues, one per line>
Call diagnose_startup again with corrected arguments. Change only what the issues require.
```
One retry only; a second failure returns a typed error to the caller (see step4 plan §4 error handling).

---

## H. Worked example (illustrative — not part of the prompt)

**Founder context (abridged):** "We built a polished dashboard and billing. We think founders will love it.
No interviews yet. 30 people liked our launch tweet." → `evidence` ≈ [{claim:"30 likes", type:observation,
strength:2}], `builds_before_validation: true`, `overall_evidence_ceiling: 2`.

**Expected diagnosis:** `current_stage: "idea_verification"` (or low-confidence `customer_problem_fit`),
`confidence ≈ 0.35`, rationale citing zero interview/behavioral evidence and a warning rule (building before
validating), `weakest_evidence: "no evidence the problem is real or painful for the target customer"`,
`riskiest_assumption: "high-fit SaaS founders feel this pain strongly enough to switch tools"`,
`next_milestone:` ~15 problem interviews with a repeated unprompted pain, `do_not_do_yet:` ["Do not add more
product/billing features", "Do not run paid acquisition"]. The guardrail (step4 §6) would independently cap
confidence here because a PMF/late stage with `overall_evidence_ceiling < 7` is not permitted.
