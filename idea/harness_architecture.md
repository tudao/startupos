# The Harness — the AI Startup OS as a trust harness around a small AI core

*A reframing of the product, prompted by the Claude Code source analysis
(`/Users/tudao/Documents/Projects/claude-code/.claude-code/claude_code_harness.md`).*
*Status: design-stage. Nothing here is built yet — the repo is at first commit. Tags below mark which
**design slice** each piece lives in (MVP / Fast-follow / Later / **Proposed** = new in this doc).*

---

## 1. The reframe

The Claude Code finding: the model is a tiny core (~1.6% of the code, in the paper's metric) wrapped in a
large **harness** (~98.4%) — a permission engine, context compaction, transparent memory, isolated
sub-agents, telemetry. The model only ever **emits a request**; the harness decides whether it runs. *The
model proposes; the harness disposes.* Trust is **located in the harness by design**, so a mistaken or
manipulated model still can't cross a boundary unchecked.

**The same is true of this product — and it is the whole product.** The "AI" in *AI Startup OS* is a few
prompts: one diagnosis call, one extraction call, one plan-generation call. That is the small core. Every
other thing we've designed — the evidence ladder, the guardrails, the knowledge cards, the loop, the
approval gate, RLS, provenance — is harness. We are not selling AI startup advice. **We are selling a
harness that makes AI startup advice trustworthy.**

### What "effect" the harness guards against — and for whom

Claude Code's harness exists to stop an immediate, irreversible, machine-caused effect: `rm -rf`, a bad
write, a leaked secret. The danger is a wrong **model**.

Ours is different, and naming the difference keeps the analogy honest:

| | Claude Code | AI Startup OS |
|---|---|---|
| The bad effect | irreversible, immediate, machine-caused | **slow, reversible, founder-borne** — months building the wrong thing |
| What's untrusted | a possibly-wrong/manipulated **model** | the model **and** a **self-deceiving founder**, jointly |
| Harness job | a hard gate at the moment of action | a hard gate on the *claim* (guardrails) **+ continuous self-correction** as evidence accrues |

So our harness is **not only a firewall** — you cannot "deny" a founder permission to build. It is more
like **instrument + flight-recorder + periodic recalibration**: the guardrails hard-cap an over-optimistic
claim, and the *loop* (re-diagnosis, the decision log with `revisit_date`) is the undo — it catches a wrong
call as the evidence comes in. The guardrails are prevention; the loop is correction. Both are harness.

---

## 2. The load-bearing principle: the founder rubber-stamps optimism

The most important thing Claude Code's design teaches us, and the part a competitor copying our feature
list would miss:

> Claude Code's harness must stay safe **even when the human approves out of habit** — users accept ~93% of
> permission prompts. So approval is consent, not verification; the AST/sandbox layers hold *regardless* of
> what the human clicks.

Our founder is worse than habitual — they are **motivated to believe they are further along than they
are**. Optimism is the job description. Therefore:

> **Principle H1 — Confirmation is not the gate.**
> "AI proposes, founder confirms" (features §0 principle 4) is **necessary but not sufficient**. A founder
> who *wants* to hear "you have PMF, go scale" will happily confirm it. The real gate is the **deterministic
> guardrail** that caps an over-optimistic diagnosis *regardless of what the founder wants to hear*.

**Build assertion (testable):** a guardrail must be able to **override or cap the LLM's stage/confidence
even when the founder would gladly accept the higher one** — e.g. "claims `product_market_fit` with zero
retention/payment evidence → cap stage at `problem_solution_fit` and confidence ≤ X." The founder can
disagree and annotate, but they cannot click their way past the evidence. This is our `bashSecurity.ts`:
the layer that runs *under* the model and *under* the human, on evidence, not enthusiasm.

This is why the **evidence strength ladder (1–9)** is the spine of the harness: it makes "is this real?" a
number the guardrails can act on, instead of a vibe the founder can talk themselves into.

---

## 3. The harness as concentric rings

The small AI core sits in the middle and is never trusted with a persisted effect. Every outward write
crosses a ring the harness controls.

```
  ┌──────────────────────────────────────────────────────────────┐
  │  HUMAN AUTHORITY — founder confirms; provenance blue/gold     │
  │  ┌────────────────────────────────────────────────────────┐  │
  │  │  PERMISSION — deterministic guardrails (cap/override)   │  │
  │  │   + RLS / service-role route gate                        │  │
  │  │  ┌──────────────────────────────────────────────────┐   │  │
  │  │  │  VALIDATION — zod over tool-use JSON              │   │  │
  │  │  │  ┌────────────────────────────────────────────┐  │   │  │
  │  │  │  │  COMPACTION — evidence → structured_context │  │   │  │
  │  │  │  │  ┌──────────────────────────────────────┐  │  │   │  │
  │  │  │  │  │  THE LOOP — diagnose→…→review→repeat  │  │  │   │  │
  │  │  │  │  │   ┌──────────────────────────────┐   │  │  │   │  │
  │  │  │  │  │   │ AI CORE — Claude proposes;   │   │  │  │   │  │
  │  │  │  │  │   │ emits structured request,    │   │  │  │   │  │
  │  │  │  │  │   │ never writes a row           │   │  │  │   │  │
  │  │  │  │  │   └──────────────────────────────┘   │  │  │   │  │
  │  │  │  │  └──────────────────────────────────────┘  │  │   │  │
  │  │  │  └────────────────────────────────────────────┘  │   │  │
  │  │  └──────────────────────────────────────────────────┘   │  │
  │  └────────────────────────────────────────────────────────┘  │
  │  Knowledge cards · memory_items · timeline_events · warnings  │
  └──────────────────────────────────────────────────────────────┘
```

---

## 4. You already have the machinery

Almost every Claude Code harness ring has an equivalent already specified in our docs. This table is the
"connect the existing features together" the analysis asked for. **Scope** is honest about design maturity,
not current build state (nothing is built yet).

| Claude Code harness ring | AI Startup OS equivalent | Specified in | Scope |
|---|---|---|---|
| `while(true)`: model→tool→repeat | **The founder loop**: diagnose→prioritize→execute→capture evidence→review→update stage | foundation §0.1, features A4 | **MVP** |
| Model emits requests, never effects | AI **proposes**; founder confirms; nothing written/sent without approval | features §0 P4, A2 | **MVP** |
| Permission engine (allow/ask/deny, deny-by-default) | (a) founder approval gate · (b) **deterministic guardrails** capping the LLM · (c) RLS + service-role route gate | §0.9, step4 G1–G7, step1 `rls.sql` | **MVP** |
| Haiku classifier + AST checks *under* the model | **Guardrails (G1–G7)** run beneath the LLM diagnosis, on evidence/signals | step4; signals from step3 §4.4 | **MVP** |
| Structured tool-use; never trust raw text | **zod-validated tool-use** for `DiagnosisResult`, plan, review | §0.2, §0.6 | **MVP** |
| Context compaction (cheap→expensive) | Evidence → **`structured_context` + `signals`** (bounded summary the model reads, not raw history) | step3 §4.4 | **MVP** |
| Transparent, inspectable, versioned memory (`CLAUDE.md`) | **`knowledge_cards`** (editable, expert-reviewed) + **`memory_items`** (founder can inspect/correct/archive) | step2 / A7; A9 | cards **MVP** · memory-inspect **Fast-follow** |
| `autoDream` memory consolidation | **Weekly review** consolidates the week → decision/assumption/memory updates | features A4 | review **MVP** · background consolidation **Proposed** |
| Isolated sub-agent (worktree, summary-only return) | **Research report**: bounded job → structured summary → *proposed* evidence/tasks, founder-approved, strength-capped | step8, A8 | **Later** |
| Lifecycle hooks (Pre/PostToolUse) | **Warning engine** fires on state transitions (premature scaling, weak-evidence-high-confidence…) | features A4 | **Fast-follow** |
| Append-only telemetry | **`timeline_events`** (append-only audit log) | step1, A9 | **MVP** |
| "Trust located in the harness" | **blue = machine / gold = human** provenance | design_guide §2 | **MVP** (design) |
| `EXTERNAL_PERMISSION_MODES` per tool | **Adviser action permission matrix** (allow/ask/deny per pipeline-tool) — *see §6* | — | **Proposed (new)** |

**The honest MVP harness** (rings that exist in the first loop): the loop · approval gate · guardrails ·
zod tool-use · `structured_context` · RLS/service-role · `timeline_events` · provenance · weekly-review
consolidation · re-diagnosis. The warning engine, memory inspection, and research sub-agent are *designed,
not yet in the MVP slice* — don't let the table oversell them.

---

## 5. Data flow of one loop "turn" (where the harness intercepts)

One founder-loop cycle is one iteration of our `while(true)`. Every numbered step is a harness ring; only
step 3 is the AI.

1. **Input** — the founder talks to the adviser or edits a structured screen. The system assembles the
   **operating context** (stage, confidence, assumptions, evidence, tasks, registry, decisions, memory,
   timeline).
2. **Compaction** — raw evidence is reduced to `structured_context` + `signals`
   (`has_paying_customers`, `has_retention_evidence`, `builds_before_validation`,
   `overall_evidence_ceiling`, …). This bounded summary is what the model reads — not the whole history.
3. **AI core** — Claude (Opus) is called with the diagnostician prompt + retrieved knowledge cards +
   the compacted context, and **emits a structured `DiagnosisResult` via tool-use only**. It writes nothing.
4. **Validation** — zod parses the tool-use output. Malformed → rejected, never persisted (§0.9: "never
   trust raw model text for persisted fields").
5. **Permission** — deterministic **guardrails** post-check the proposal and may **cap/override** stage &
   confidence (Principle H1). This runs *regardless of founder eagerness*. The capped values, plus
   `guardrail_applied` and the contributing `card_ids` + `raw_confidence`, are recorded for replay.
6. **Human authority** — the *guarded* result is shown to the founder as **blue** (machine). The founder
   confirms or annotates; their decision is recorded as **gold** (human). RLS/service-role ensures the
   write is scoped to *their* startup (never a client-supplied `startup_id`).
7. **Persist + audit** — `diagnoses` (+ model, card_ids, raw_confidence, guardrail_applied),
   `assumptions`, `timeline_events`; a `loop_cycle` opens.
8. **Self-correction across cycles** — new evidence triggers **re-diagnosis** (reads evidence +
   assumptions, not just onboarding); the **decision log** + `revisit_date` are the undo. A wrong call in
   cycle *n* is caught by the evidence of cycle *n+1*. This is the part Claude Code doesn't need and we do.

---

## 6. Where the harness is thin — gaps to close

The mapping shows we have the *machinery*; these are where it isn't yet load-bearing.

- **G-a · Promote guardrails to a first-class subsystem.** Today they're described as a "lightweight
  post-check" (foundation §0.3). If trust lives here (Principle H1), they deserve: a **declarative,
  admin-tunable** rule set (features C2 "guardrail tuning" already gestures at this), each rule citing the
  evidence/signal it acts on, with **firing-rate + golden-set eval** (C4 "diagnosis vs expert-labeled
  set"). A guardrail you can't measure is a guardrail you can't trust.
- **G-b · The adviser needs a `canUseTool` permission matrix (the most literal lift from Claude Code).**
  The adviser calls the step4/6/7/8 pipelines **as tools** (features A2 architecture note) — that is exactly
  Claude Code's tool-use, so it needs the same allow/ask/deny gate, not just "founder confirms":
  | Adviser action | Posture |
  |---|---|
  | answer from context, draft evidence/assumption/decision, re-diagnose, generate plan | **ask** (founder confirms the write) |
  | send any external message; make a legal/financial claim; auto-accept its own diagnosis | **deny** (never, per §0.9) |
  | read the founder's own context | **allow** |
  Make this an explicit, versioned matrix — it is the clearest place the harness thesis turns into code.
- **G-c · Make every diagnosis replayable/explainable.** The `diagnoses` row already stores `model`,
  `card_ids`, `raw_confidence`, `guardrail_applied` — surface them: "this stage came from *these* cards;
  confidence was capped from `raw` to `final` because *this* guardrail fired." That is the harness's
  transparency property (features A3 "show why", A7 explainability) and it is nearly free given the columns.
- **G-d · Background memory consolidation (`autoDream` analogue).** `memory_items` get extracted but never
  consolidated. A periodic dedupe/prune/promote pass keeps memory honest as it compounds. Low priority,
  but name it so it isn't forgotten.

---

## 7. Where the durable advantage actually is

"The harness is the moat" overclaims — a guardrail set and an evidence ladder are **replicable** (Claude
Code's own harness was reverse-engineered from the binary; OpenClaw exists). What the harness gives us is
where **trust and value are located**, which is necessary but copyable. The *durable* edge is in the rings
that **compound**:

- **Per-startup, founder-corrected memory** (`memory_items` + the whole evidence/decision history) — a
  switching cost that grows every week the founder uses it.
- **The expert-reviewed knowledge-card library** — curated, original content moving through
  `unreviewed → approved`, hard to clone because it's editorial, not code.
- **The guardrail golden-set / eval loop** (C4) — every diagnosis labeled against expert judgment tunes the
  gates over time. The harness that *learns where it was wrong* is the one a competitor can't copy by
  reading our schema.

The harness makes the product trustworthy on day one; these three make it *defensible* on day 365.

---

## 8. What this means for the build

**This adds essentially no scope. It relabels and tightens what is already planned.** The recommendation is
to treat the scattered decisions in §4 as **one named subsystem — "the harness" — with one owner**, and to
hold every step against it:

- The only genuinely new artifact is **the adviser permission matrix (§6 G-b)** — and that's a config
  table plus a gate function, not a feature.
- Everything else is discipline: guardrails get measured (G-a), diagnoses get explained (G-c), and
  Principle H1 ("confirmation is not the gate") becomes an acceptance test on step4 — *a guarded diagnosis
  cannot be raised past its evidence by founder approval alone.*

The one-line version for the team: **the founder loop is our `while(true)`, Claude is the small core inside
it, and everything that makes a startup decision trustworthy lives in the rings around it. Build the rings
as deliberately as Claude Code built theirs.**
