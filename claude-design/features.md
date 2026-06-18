# Features & User Journeys

The functional spec for the AI Startup Operating Framework (SaaS plugin). It lists **what the app does**
and the **end-to-end journeys** for the two roles: **Founder** (the user) and **Admin**.

Companion docs: [`technology_guide.md`](./technology_guide.md) (the stack) and the build plans in
[`/steps`](../steps/README.md) (schema, contracts, the diagnosis/loop pipelines). Data shapes referenced
here are defined in [`steps/step0-foundation/contracts.json`](../steps/step0-foundation/contracts.json).

**Maturity tags:** `[MVP]` = the first working loop (steps 1–7) · `[Fast-follow]` = right after ·
`[Later]` = post-MVP (integrations, full admin suite). Tags are guidance, not contracts.

---

## 0. Product principles

1. **Stage-aware, evidence-based.** The app always knows the startup's stage and judges it by evidence
   quality, not founder enthusiasm. It tells founders what to do *and what not to do yet*.
2. **Conversational first.** The **AI Adviser** is the primary way the founder communicates — natural
   language in, grounded guidance out. Structured screens are *views* of the same data; the founder never
   has to fill a form when they'd rather just talk.
3. **Persistent memory.** Stage, evidence, assumptions, decisions, tasks, accounts, and metrics persist and
   compound over time. That memory is the product's real value.
4. **Founder-reviewable.** The AI proposes; the founder confirms. Nothing important is written or sent
   without approval, and the founder can inspect and correct what the AI believes.

## Roles

| Role | Who | Core need |
|---|---|---|
| **Founder** (user) | Solo / small-team SaaS founder | "Where am I, what do I do next, what should I ignore?" |
| **Admin** | Internal operator / expert reviewer | Manage the knowledge base, operate the AI safely, watch the platform |

Admin has a sub-capability, **Expert Reviewer**, focused only on approving/disputing knowledge cards.

---

# Part A — Feature catalog

## A1. Identity & startup profile
- **Sign up / log in** `[MVP]` — email/password, cookie session (see tech guide §7).
- **Startup profile** `[MVP]` — name, one-liner, ICP, problem, business model (default `saas`), current stage.
- **Multi-startup** `[Later]` — one founder can hold several startups; each is its own tenant.

## A2. AI Adviser — the conversational spine `[MVP core]`
The single most important interaction surface. Designed for **convenient communication**:
- **Always accessible** — a persistent adviser dock on every screen + a full adviser page. The founder can
  ask anything, anytime: *"Where am I?", "What's my riskiest assumption?", "Is this enough evidence?",
  "Should I build billing yet?", "Should I pivot?"*
- **Context-aware** — the adviser reads the full operating context (stage, confidence, assumptions,
  evidence, tasks, registry, decisions, memory, timeline) before answering. Answers cite the founder's own
  evidence, not generic advice.
- **Actionable / bi-directional** — the founder can *do the work by talking*. The adviser calls the same
  backend pipelines as **tools** (so chat and forms stay consistent):
  - paste an interview note → adviser extracts pains/quotes and **proposes evidence items** (founder confirms).
  - "I talked to 5 founders this week, here's what I heard" → **proposes assumption updates + a weekly review draft**.
  - "what should I do next?" → **runs/links the action plan** (step6).
  - "re-check my stage" → **runs diagnosis** (step4).
  - "we're going to narrow to X" → **drafts a decision** for the log (step7).
- **Multiple input modes** — type, **paste** (notes, metrics, transcripts); voice `[Later]`.
- **Honest mentor tone** — encouraging but evidence-based; always willing to say "not yet."
- **Proactive, not noisy** — surfaces warnings (below) and a weekly nudge; never spams.
- **Reviewable & safe** — every write is a proposal the founder accepts/edits; the adviser never sends
  external messages or makes legal/financial claims (guardrails, foundation §0.9).

> Architecture note: the adviser is a thin conversational layer over the step4/6/7/8 pipelines exposed as
> tools. "Talk to the adviser" and "use the structured screen" write the same rows.

## A3. Diagnosis & stage engine
- **Onboarding diagnosis** `[MVP]` — the 11-question intake (foundation §0.7), delivered conversationally by
  the adviser or as a stepped form (step3). Stores raw answers + AI-extracted structured context.
- **Stage diagnosis result** `[MVP]` — current stage, confidence (0–1) + rationale, weakest evidence,
  riskiest assumption, next milestone, **do-next** and **do-not-do-yet** (step4 `DiagnosisResult`).
- **Re-diagnosis** `[MVP]` — re-runs on new evidence so the stage actually moves as the founder learns
  (reads evidence + assumptions, not just onboarding — step4 §3.6).
- **Stage scores & transparency** `[Fast-follow]` — per-stage fit scores; show *why* the stage was chosen.

## A4. The founder loop
The core cycle: **diagnose → prioritize → execute → capture evidence → review → update stage → repeat.**
- **Assumption tracker** `[MVP]` — riskiest assumption + the assumption ledger (category, risk, status:
  untested/testing/supported/weakened/invalidated), linked to evidence.
- **Action plan + tasks** `[MVP]` — AI-generated, tied to the current stage and riskiest assumption. Each
  task: title, why it matters, assumption tested, success criteria, evidence to collect, timebox, status
  (step6). Founder accepts/edits a draft plan.
- **Evidence repository & capture** `[MVP]` — 7 evidence types (interview note, customer quote, metric,
  campaign result, payment signal, prototype feedback, observation), each on the **1–9 strength ladder**,
  optionally linked to an assumption (step7).
- **Weekly review** `[MVP]` — the 7 review questions; updates assumptions/stage, **records a decision**,
  closes the loop cycle, and triggers the next diagnosis + plan (step7). This is what makes founders return.
- **Decision log** `[MVP]` — pivot / persevere / narrow / pause / scale / research, with context, rationale,
  evidence, and a revisit date.
- **Loop cycles & progress map** `[Fast-follow]` — each diagnose→review cycle as a visible journey; a
  progress map across the five stages.
- **Warning engine** `[Fast-follow]` — detects premature scaling, building-before-validating, weak evidence
  + high confidence, ICP thrash, compliments-without-commitment, ignored retention, stuck tasks.

## A5. Founder dashboard `[MVP]`
A focus-first cockpit (not a generic analytics page) that answers **"what should I focus on next?"** —
current stage, confidence, weakest evidence, riskiest assumption, current action plan, evidence repository,
recent timeline, and the SaaS setup checklist (step5). One primary CTA pushes into the next loop step.

## A6. SaaS operating registry & checklist
- **Account registry** `[MVP, read-first]` — vendors with owner, MFA, renewal date, cost, plan, criticality.
  Seeded from onboarding Q9 ("tools and accounts you've set up"), founder-confirmed.
- **Subscription registry** `[Fast-follow]` — billing records, renewals, spend.
- **SaaS setup checklist** `[MVP]` — stage-appropriate setup (domain, email, password manager/MFA, repo,
  hosting, DB, billing, analytics, support) surfaced on the dashboard; tells the founder what's premature.
- **Renewal / MFA / spend alerts** `[Later]`.

## A7. Knowledge layer (founder-facing) `[Fast-follow]`
- Relevant **principles / rules** surfaced in context (the cards behind a diagnosis or warning), in original
  language, so advice is explainable — "here's the principle this is based on."

## A8. Research reports `[Later — deferrable]`
- Structured reports (market map, customer segment, competitor, pricing, channel, technical feasibility).
- Every report **feeds back into the OS** as proposed assumptions / evidence / tasks / decisions / memory,
  applied only on founder approval; desk-research evidence is capped at low strength (step8).

## A9. Memory & timeline
- **Durable memory** `[Fast-follow]` — extracted facts (profile, preference, constraint, learning) the
  adviser carries forward; the founder can **inspect, correct, archive** (trust control).
- **Timeline / activity log** `[MVP]` — append-only record of diagnoses, evidence, decisions, plan changes.

## A10. Engagement & wellbeing `[Fast-follow]`
- Daily greeting grounded in current context; "today's focus" instead of an overwhelming task list; small-wins
  log; weekly "what you learned" recap; gentle nudges when the founder avoids the hard thing.

## A11. Export & integrations `[Later]`
- Export to Markdown / Notion; integrations (GitHub, Stripe, Vercel, Supabase, analytics, support) to reduce
  manual entry where the pain is proven.

---

# Part B — Founder journey (end to end)

### B1. First run (day 1)
1. **Sign up** → land in the **AI Adviser**, which greets the founder and explains it will run a quick health
   check (not a long form).
2. **Onboarding conversation** — the adviser asks the 11 questions naturally (or the founder picks the stepped
   form). Answers are saved raw + structured; Q9 stages the account registry.
3. **First diagnosis** — the adviser returns the stage card: *"You're in Customer–Problem Fit, not MVP stage
   yet (confidence 0.42). Weakest evidence: no proof the pain is strong enough to switch tools. Riskiest
   assumption: …. Next milestone: 15 problem interviews. Do next: …. Do **not** build billing yet."*
4. **First action plan** — a draft plan tied to the riskiest assumption appears; the founder accepts/edits.
   The dashboard now shows the focus.

### B2. The weekly loop (the habit)
1. **Execute** the plan's tasks during the week.
2. **Capture evidence** — the convenient path: paste interview notes / metrics into the adviser → it proposes
   structured evidence items (typed + strength-rated) → founder confirms. (Or use the evidence form.)
3. **Weekly review** — the adviser walks the 7 questions, drafts answers from the week's evidence, and asks
   the founder to confirm the **decision** (persevere / narrow / pivot / …).
4. **Re-diagnosis & next plan** — submitting the review closes the cycle, re-runs diagnosis over the new
   evidence (stage/confidence may move), and a fresh action plan appears. The loop re-arms.

### B3. Ongoing / anytime
- **Ask the adviser** anything — it answers from the founder's own context and can act on request
  (log evidence, update an assumption, record a decision, re-check the stage).
- **Heed warnings** — the adviser flags premature scaling / weak-evidence-high-confidence and suggests the
  real next step.
- **Keep the registry current**; run **research** when a bounded strategic question comes up `[Later]`.
- **Inspect memory** — correct anything the adviser got wrong about the startup.

> The through-line: the founder mostly *talks to the adviser*; the structured screens (dashboard, plan,
> evidence, review, registry) are there when they want to see or edit the underlying state directly.

---

# Part C — Admin journey

Admin is the internal surface for running the product safely. Four areas: **Knowledge**, **Operations**,
**Dashboard**, **Analytics**. (Mostly `[Fast-follow]`/`[Later]`; the MVP can seed via scripts, but these are
the target.)

### C1. Knowledge management
- **Card library CRUD** — manage `knowledge_cards` across the 7 types (stage definition, stage gate, evidence
  strength, interview rule, warning rule, SaaS ops, action template), in original language.
- **Expert-review workflow** — move cards through `unreviewed → reviewed → approved / disputed`; the
  **Expert Reviewer** sub-role lives here. Diagnosis can be configured to prefer approved cards.
- **Provenance, confidence & conflicts** — source notes/citations, confidence level, and conflicts between
  cards (so the AI can reason about disagreement rather than assert one truth).
- **Diagnosis questions** — edit the canonical onboarding questions and their structured-context mapping.
- **Bulk import / seed & versioning** — idempotent JSON import (slug-keyed upsert); versioned knowledge
  releases `[Later]`.

### C2. Operations
- **Model & prompt config** — which Claude model per task (Opus for diagnosis/review, Sonnet for
  extraction/summaries), prompt versions, and the structured-output (tool) schemas.
- **Guardrail tuning** — thresholds for the deterministic diagnosis guardrails (e.g. cap confidence when PMF
  is claimed without retention/payment evidence) and the warning engine.
- **AI cost & usage** — token/cost per diagnosis, per review, per founder; spend trends and anomaly alerts.
- **Reliability** — error rate, latency, model timeouts/retries; failed extractions/diagnoses queue.
- **Feature flags & environment** — toggle research, adviser actions, integrations; oversee secrets posture.

### C3. Platform dashboard
- Counts of founders / startups / active loop cycles; **stage distribution** across all startups; diagnoses
  and weekly reviews per period; cards driving the most diagnoses; system health at a glance.

### C4. Analytics
- **Product metrics** — diagnosis completion, % accepting their stage, weekly active founders, task completion,
  evidence added per startup, weekly-review completion, 7/14/30-day return, free→paid conversion, retention.
- **Outcome metrics** — founders completing interviews, launching landing pages, shipping MVPs after
  validation, reaching first paying customer, improving retention.
- **AI quality / eval** — diagnosis vs. expert-labeled golden set (does the AI match expert judgment?);
  guardrail firing rates; drift over prompt/model versions.
- **Knowledge analytics** — card usage, disputed-card impact, coverage gaps by stage/type.

### C5. Admin authorization
- Admin and Expert Reviewer are roles resolved server-side; admin data routes use the service-role client and
  are gated by `requireRole('admin')` (tech guide §7). Founders never see admin surfaces.

---

# Part D — Feature → role → step quick reference

| Feature | Founder | Admin | Build step | Tag |
|---|---|---|---|---|
| Auth & startup profile | ✓ | manages users | step1 | MVP |
| **AI Adviser (conversational)** | ✓ primary | configures prompts/models | wraps step4/6/7/8 | MVP core |
| Onboarding diagnosis | ✓ | edits questions | step3 | MVP |
| Stage diagnosis & re-diagnosis | ✓ | tunes guardrails | step4 | MVP |
| Assumption tracker | ✓ | — | step4/7 | MVP |
| Action plan + tasks | ✓ | — | step6 | MVP |
| Evidence capture & repository | ✓ | — | step7 | MVP |
| Weekly review (closes loop) | ✓ | — | step7 | MVP |
| Decision log | ✓ | — | step7 | MVP |
| Founder dashboard | ✓ | — | step5 | MVP |
| SaaS registry & checklist | ✓ | — | step1/5 | MVP→Fast-follow |
| Warning engine | ✓ | tunes rules | step4/7 | Fast-follow |
| Knowledge layer (explainability) | ✓ reads | ✓ authors/reviews | step2 | Fast-follow |
| Memory inspect/correct | ✓ | — | foundation | Fast-follow |
| Research reports | ✓ | — | step8 | Later |
| Platform dashboard & analytics | — | ✓ | — | Fast-follow→Later |
| Knowledge admin & expert review | — | ✓ | step2 | Fast-follow |
| Ops: models/prompts/cost/eval | — | ✓ | — | Fast-follow→Later |
| Export & integrations | ✓ | configures | — | Later |

---

## Open questions for you
1. **Adviser in the MVP:** ship the conversational adviser as the *primary* surface from day one (it wraps the
   step3/4/6/7 pipelines as tools), or start form-first and layer the adviser in as a fast-follow? *(I've
   written it as MVP-core per your emphasis on convenient communication.)*
2. **Admin in the MVP:** seed/operate via scripts initially and build the admin UI as fast-follow, or is an
   admin console needed in the first cut?
3. **Expert reviewers:** internal-only, or eventually an external advisor marketplace (it changes the
   knowledge-review and auth model)?
