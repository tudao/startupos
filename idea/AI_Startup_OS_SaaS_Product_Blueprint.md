# AI Startup OS SaaS Product Blueprint

Date: 2026-06-18

## 1. Product Definition

Build a SaaS that guides founders through the startup journey with a practical, stage-based operating system.

The product is not just a chatbot and not just a knowledge base. It is a founder learning loop:

```text
Diagnose -> Identify riskiest assumption -> Create action plan -> Execute -> Capture evidence -> Analyze -> Decide -> Repeat
```

The long-term vision:

> An AI startup mentor, research analyst, operating system, and company memory that helps founders make evidence-based progress while making the journey clearer, lighter, and more motivating.

The first implementation should focus on SaaS founders, but the core should stay business-model-neutral so later plugins can support AI products, agencies, marketplaces, ecommerce, communities, and service businesses.

## 2. Important Answer: Do We Need To Photograph Every Page?

No. Do not build the product by photographing every page of Startup Science or other books.

Better approach:

1. Use Startup Science as inspiration for the journey and stage logic.
2. Convert important lessons into original concepts, rules, rubrics, checklists, and diagnostic questions.
3. Store citations, page references, and short notes for provenance.
4. Avoid copying proprietary wording, diagrams, exercises, or long excerpts into the commercial product.
5. Add expert review so the knowledge becomes trusted product logic, not raw book content.

The knowledge layer should store original "knowledge cards", not full book pages.

Example knowledge card fields:

| Field | Purpose |
|---|---|
| `title` | Human-readable concept name |
| `source` | Book, article, expert, research paper, internal observation |
| `source_reference` | URL, page reference, citation, or internal note |
| `stage` | Idea, Customer-Problem Fit, Problem-Solution Fit, PMF, Scale |
| `principle` | The distilled startup principle |
| `diagnostic_rule` | How the AI should use the principle |
| `evidence_required` | What proof is needed |
| `anti_pattern` | What founders commonly do wrong |
| `suggested_actions` | Tasks or experiments |
| `confidence` | Low, medium, high |
| `expert_review_status` | Unreviewed, reviewed, approved, disputed |
| `conflicts_with` | Other cards that may disagree |

Startup Science is enough for a small MVP stage map. It is not enough for the full product because the SaaS needs customer discovery, experiments, positioning, analytics, operations, founder psychology, and business-model-specific execution. The solution is not to add every book at once. The solution is to normalize all sources into the same product ontology.

## 3. Source Stack

Use a layered source stack instead of one master framework.

| Layer | Sources | Product role |
|---|---|---|
| Journey/stages | Startup Science | Founder stage map and evidence gates |
| Scientific method | Steve Blank, Lean Startup | Hypotheses, experiments, pivot/persevere |
| Task coverage | Disciplined Entrepreneurship | Venture-building task library |
| Customer understanding | Mom Test, JTBD, Value Proposition Canvas | Better interviews, pains/gains, jobs, buying triggers |
| Evidence quality | Lean Analytics, PMF heuristics, retention analysis | Metrics, signal strength, stage gates |
| Positioning/GTM | Obviously Awesome, Demand-Side Sales, PLG | Market framing, sales narrative, activation |
| Operations | SaaS operating checklist | Accounts, security, billing, analytics, support |
| Expert layer | Advisors, mentors, operators | Verification, dispute resolution, practical judgment |

Potential conflicts between sources are expected. Handle them with applicability tags:

- Stage: idea, validation, MVP, PMF, scale.
- Business model: SaaS, marketplace, agency, ecommerce.
- Company type: bootstrapped, VC-backed, solo founder, team.
- Context: B2B, B2C, AI product, regulated industry, enterprise sales, PLG.

The AI should not say "the framework says X" as universal truth. It should say "given your stage, evidence, constraints, and business model, X is the most useful next lens."

## 4. Product Modules

### 4.1 Knowledge Spine

The verified base knowledge that powers diagnosis and advice.

MVP scope:

- 50-100 knowledge cards.
- 5-stage startup model.
- Evidence quality rubric.
- SaaS plugin checklist.
- Interview rules.
- Experiment templates.
- "Do not do this yet" warning rules.

Later:

- Expert-reviewed cards.
- Source comparison view.
- Versioned framework releases.
- Customer-specific knowledge packs.
- Industry-specific plugins.

### 4.2 User Context Data

The founder memory layer.

Core objects:

| Object | Examples |
|---|---|
| Founder profile | Experience, strengths, constraints, motivation style |
| Startup profile | Idea, ICP, problem, offer, stage, business model |
| Goals | 30-day, 90-day, yearly, funding, revenue, learning |
| Assumptions | Customer, problem, channel, pricing, solution, retention |
| Evidence | Interviews, metrics, experiments, payments, feedback, notes |
| Decisions | What was decided, why, when, based on what |
| Tasks | Action plan, due dates, status, blockers |
| Assets | Domain, landing page, prototype, pitch, docs |
| Accounts | Domain, email, GitHub, hosting, billing, analytics |
| Metrics | Activation, retention, MRR, churn, conversion, CAC |
| Emotional context | Energy, confidence, frustration, preferences, working style |

Memory should be layered:

1. Raw events: chats, uploaded notes, research reports, interview transcripts.
2. Extracted facts: structured fields pulled from raw events.
3. Working summary: current concise understanding of the startup.
4. Durable profile: facts that should persist over time.
5. Retrieval index: searchable source-backed memory.
6. Audit log: what changed, when, and why.

The user needs controls to inspect, correct, archive, and delete memory.

### 4.3 Research Engine

The research engine should answer bounded strategic questions, not produce generic reports.

Workflow:

```text
Research brief -> Decompose questions -> Search sources -> Rate source quality -> Synthesize -> Identify implications -> Recommend experiments/tasks -> Save to context
```

Research types:

- Market map.
- Customer segment research.
- Competitor and alternatives research.
- Pricing research.
- Channel research.
- SEO/content opportunity research.
- Technical feasibility research.
- Legal/compliance scan for expert review.
- Fundraising/investor landscape research.

Every research output should include:

- What was researched.
- Key findings.
- Confidence level.
- Source list.
- Contradictions or unknowns.
- Implications for this founder.
- Recommended next action.
- Memory updates proposed.

### 4.4 AI Adviser Interface

The UI should feel like a mentor cockpit, not an empty chat box.

Core areas:

- Chat adviser.
- Founder health check.
- Startup stage dashboard.
- Current riskiest assumption.
- Current action plan.
- Evidence repository.
- Research workspace.
- Weekly review.
- Decision log.
- SaaS operating checklist.
- Account/subscription registry.
- Daily greeting or motivation.

The adviser should always be able to answer:

- Where are we?
- What are we trying to prove?
- What evidence do we have?
- What is weakest?
- What should we do next?
- What should we avoid for now?
- What did we learn recently?
- Are we repeating a mistake?

### 4.5 Feedback Loop And Iteration

This is the core product loop.

1. Diagnose current state.
2. Pick one milestone.
3. Pick the riskiest assumption.
4. Create an action plan.
5. User executes.
6. User uploads results.
7. AI analyzes evidence.
8. AI updates stage, confidence, assumptions, and context.
9. AI recommends next loop.

Loop artifacts:

| Artifact | Purpose |
|---|---|
| Startup snapshot | Current state at loop start |
| Action plan | What the user will do |
| Evidence package | Results from the action plan |
| Learning memo | What changed after evidence |
| Decision | Pivot, persevere, narrow, pause, scale, research |
| Next loop | Updated plan |

### 4.6 Analysis And Warning Engine

The adviser should watch historical data and detect patterns.

Warnings:

- User is building before validating the problem.
- User is researching too long without customer contact.
- User has weak evidence but high confidence.
- User is changing ICP too often.
- User is getting compliments but no commitment.
- User is investing in infrastructure too early.
- User is ignoring churn/retention.
- User has repeated the same blocked task for weeks.
- User has no clear metric for the current stage.
- User is burning energy on low-leverage work.

Positive signals:

- Repeated customer pain language.
- Strong willingness to pay.
- Users adopting without heavy persuasion.
- Retention improving.
- Shorter time to value.
- Clearer positioning.
- Increasing evidence quality.
- Consistent weekly progress.

## 5. Diagnostic Framework

Use five stages.

| Stage | Main question | Required evidence |
|---|---|---|
| 1. Idea Verification | Is this worth exploring? | Clear ICP, problem hypothesis, alternatives, market logic |
| 2. Customer-Problem Fit | Is the problem real, painful, frequent, and reachable? | Interview clusters, repeated pain, current workaround, urgency |
| 3. Problem-Solution Fit | Does the proposed solution match the customer's desired progress? | Prototype/demo feedback, commitment, objections, pricing signal |
| 4. Product-Market Fit | Are users adopting, returning, and paying? | Activation, retention, conversion, usage, revenue, referrals |
| 5. Transition to Scale | Can growth become repeatable and profitable? | Repeatable channel, unit economics, retention, operations |

Evidence strength levels:

1. Opinion.
2. Founder intuition.
3. Anecdote.
4. Interview pattern.
5. Behavioral signal.
6. Prototype commitment.
7. Payment or signed intent.
8. Retention/usage cohort.
9. Repeatable economics.

The system should score stage confidence from evidence quality, not from founder enthusiasm.

## 6. SaaS Plugin

The SaaS plugin adds operational specificity.

SaaS setup modules:

- Domain and DNS.
- Business email.
- Password manager and MFA.
- GitHub organization.
- Hosting.
- Database/backend.
- Auth.
- Billing.
- Analytics.
- Error monitoring.
- Transactional email.
- Support inbox.
- Knowledge base.
- Legal/admin folder.
- Account registry.
- Subscription registry.
- Release workflow.
- Customer feedback system.

SaaS stage metrics:

| Stage | Metrics |
|---|---|
| Idea | ICP clarity, interview target list, problem score |
| Customer-Problem Fit | Interview count, pain frequency, urgency, workaround quality |
| Problem-Solution Fit | Demo conversion, waitlist quality, preorders, objection patterns |
| PMF | Activation, retention, paid conversion, MRR, churn, usage depth |
| Scale | CAC, LTV, payback, gross margin, support load, expansion revenue |

## 7. MVP Build Sequence

### MVP 0: Founder Diagnosis OS

Build first:

- Chat-based diagnosis.
- Startup profile.
- Stage result and confidence.
- Evidence gap analysis.
- Riskiest assumption.
- Next milestone.
- Action plan.
- Weekly review.
- Basic memory summary.
- Evidence repository.
- SaaS checklist.

Do not build yet:

- Deep integrations.
- Autonomous agents.
- Complex multi-user permissions.
- Large content library.
- Full expert marketplace.

### MVP 1: Research And Evidence Loop

Add:

- Research briefs.
- Competitor research.
- Interview note summarizer.
- Evidence scoring.
- Decision log.
- Memory correction UI.
- Daily founder greeting.
- Warning engine.

### MVP 2: Operating Cockpit

Add:

- Account/subscription registry.
- Metrics dashboard.
- Task board.
- Notion/Markdown export.
- GitHub/Stripe/PostHog integrations.
- Expert review console.
- Business-model plugin architecture.

## 8. What Is Missing From The Current Concept

The current concept is strong, but these additions would make it much more valuable:

1. Knowledge governance: provenance, versioning, expert review, conflicts, source quality.
2. Evidence scoring: advice should change based on evidence strength.
3. Memory management: users must inspect and correct what the AI believes.
4. Action-plan accountability: each loop needs tasks, due dates, results, and learning.
5. Research protocols: research should be structured, sourced, and tied to decisions.
6. Warning engine: the system should call out premature scaling and false positives.
7. Founder psychology: motivation, confidence, fear, fatigue, and momentum matter.
8. Expert layer: allow advisors/operators to verify cards, rubrics, and user plans.
9. Evaluation harness: test whether AI diagnoses match expert judgment.
10. Trust/privacy layer: startup data is sensitive and must be controlled carefully.

## 9. Emotional Product Layer

The journey should feel inspiring, not punishing.

Useful emotional features:

- Daily greeting based on current context.
- Progress map through the startup journey.
- Weekly "what you learned" recap.
- Small wins log.
- Founder reflection prompts.
- Encouraging but honest mentor tone.
- "Today's focus" instead of overwhelming task lists.
- Gentle warnings when the founder avoids the real hard thing.

The product should make the founder feel:

- Less alone.
- Less confused.
- More focused.
- More honest about evidence.
- More excited to keep going.

## 10. Product North Star

The product should optimize for:

> Evidence-based founder progress per week.

Possible internal metrics:

- Weekly review completion.
- Evidence items added.
- Assumptions tested.
- Stage confidence change.
- Action plan completion.
- Time from insight to next action.
- Number of avoided premature tasks.
- User-reported clarity and motivation.

## 11. Sources Consulted

- Startup Science by Masayuki Tadokoro, user-provided book photos and handoff notes.
- Steve Blank, Customer Development / Lean LaunchPad: https://steveblank.com/category/customer-development/
- The Lean Startup principles: https://theleanstartup.com/principles
- Disciplined Entrepreneurship: https://www.d-eship.com/
- MIT Martin Trust Center: https://entrepreneurship.mit.edu/
- Strategyzer Value Proposition Canvas: https://www.strategyzer.com/library/the-value-proposition-canvas
- The Mom Test: https://www.momtestbook.com/
- Jobs to Be Done, Christensen Institute: https://www.christenseninstitute.org/theory/jobs-to-be-done/
- Obviously Awesome, April Dunford: https://www.aprildunford.com/books
- Retrieval-Augmented Generation paper: https://arxiv.org/abs/2005.11401
- Generative Agents memory/reflection/planning paper: https://arxiv.org/abs/2304.03442
- U.S. Copyright Office Fair Use Index: https://www.copyright.gov/fair-use/
