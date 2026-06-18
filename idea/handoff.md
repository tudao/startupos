# Handoff: AI Startup Operating Framework

Last updated: 2026-06-18

## Current Goal

Develop the product concept for an **AI Startup Operating Framework**: a stage-based AI operating system that helps founders diagnose where their startup is, understand what evidence is missing, decide what to do next, and manage the operating systems required to build the company.

The product should be general at the core, with business-model-specific plugins.

First plugin:

> SaaS Founder Plugin

## Key Strategic Decision

Do **not** position this only as an "AI SaaS business helper."

Position it as:

> **AI Startup Operating Framework**

Then support plugins such as:

- SaaS
- AI product
- Marketplace
- Agency
- Ecommerce
- Community/course
- Local/service business

Recommended launch wedge:

> **AI Startup Operating Framework, starting with the SaaS Founder Plugin.**

This keeps the vision broad but makes the first product specific and useful.

## Core Product Thesis

Founders do not need only more AI-generated outputs like business plans, pitch decks, or website copy.

They need a persistent operating system that knows:

- What stage the startup is in.
- What the founder is trying to achieve.
- What evidence exists.
- What evidence is missing.
- What assumption is riskiest.
- What task should happen next.
- What is premature and should be avoided.
- What systems, accounts, metrics, and workflows are needed for their business model.

Core loop:

```text
Diagnose -> Prioritize -> Execute -> Capture Evidence -> Review -> Update Stage -> Repeat
```

## Startup Science Insight

The user provided photos of the book *Startup Science* by Masayuki Tadokoro, Vietnamese edition.

Important conclusion:

Startup Science is a strong inspiration for the **venture-development backbone** because it uses a staged validation model:

1. Idea verification.
2. Customer-problem fit.
3. Problem-solution fit.
4. Product-market fit.
5. Transition to scale.

Recommendation:

- Use this style of staged validation as inspiration.
- Do **not** copy the book's proprietary wording, diagrams, or exercises directly.
- Create an original stage model, evidence gates, scoring rubric, founder workflows, and templates.

Product interpretation:

- Startup Science-style model tells the founder **where they are**.
- Company OS tells the founder **how to operate at that stage**.
- Plugins tell the founder **what their specific business model requires**.
- AI connects everything by diagnosing, prioritizing, drafting, summarizing, and keeping the system current.

## Additional Backbone Sources

Use Startup Science as the main stage inspiration, but build the product backbone from a synthesis of startup frameworks and research.

Recommended source stack:

| Source | Product use |
|---|---|
| Startup Science | Macro journey from idea validation to scale |
| Steve Blank / Customer Development | Hypotheses, customer discovery, searching for a repeatable business model |
| The Lean Startup | Build-measure-learn, MVPs, validated learning, pivot/persevere |
| Disciplined Entrepreneurship | Detailed venture-building task library |
| Value Proposition Design / Business Model Canvas | Customer pains/gains, value proposition fit, business model structure |
| The Mom Test | Customer interview quality and avoiding false positives |
| Jobs to Be Done / Demand-Side Sales | Customer progress, switching triggers, buying context |
| Lean Analytics | Stage-specific metrics and one-metric focus |
| Brian Balfour PMF checkpoints | PMF scoring via survey signal, engagement, retention, meaningful usage |
| Obviously Awesome | Positioning, category selection, differentiated value |
| Product-Led Growth | SaaS onboarding, activation, self-serve conversion |
| Founder's Dilemmas | Founder/team/equity/control risks |

Research to convert into product risk rules:

- Scientific method for startups: require explicit hypotheses, experiments, and falsifiable evidence.
- Software startup failure: detect when founders skip problem/solution learning and rush into product launch.
- Entrepreneurial software development: balance MVP speed, technical debt, testing, and customer involvement.
- Continuous experimentation: keep experiments lightweight enough for early startups to actually use.

Design rule:

> Stage model + evidence gates + task library + metric system + business-model plugin.

## Five-Stage Diagnostic Model

Use this as the working core model:

| Stage | Founder question | Main risk |
|---|---|---|
| 1. Idea Verification | Is this idea worth exploring? | Mistaking excitement for demand |
| 2. Customer-Problem Fit | Is the problem real, painful, and frequent? | Building for an imagined problem |
| 3. Problem-Solution Fit | Does the solution match what customers want? | Solving the right problem the wrong way |
| 4. Product-Market Fit | Are users adopting, returning, and paying? | Scaling too early |
| 5. Transition to Scale | Can growth become repeatable and profitable? | Buying unprofitable growth |

## First Diagnosis Flow

The first user experience should feel like a founder health check.

Ask:

1. What are you building?
2. Who is the target customer?
3. What problem are you solving?
4. Why is the problem urgent now?
5. What have you done so far?
6. What evidence do you have?
7. What is your goal for the next 30 to 90 days?
8. What assets already exist?
9. What tools and accounts have you set up?
10. What is the biggest uncertainty?
11. What constraints do you have?

Return:

- Current stage.
- Confidence score.
- Weakest evidence.
- Riskiest assumption.
- Next milestone.
- What to do next.
- What not to do yet.
- Operating tasks.
- Plugin-specific tasks.

Example desired output:

> "You are in Customer-Problem Fit, not MVP stage yet. Your next milestone is to complete 15 problem interviews with high-fit SaaS founders. Do not build advanced billing or automations yet."

## Core Startup OS Modules

The core product should include:

- Startup profile.
- Founder goals.
- Stage diagnosis.
- Assumption tracker.
- Evidence repository.
- Experiment board.
- Task system.
- Weekly review.
- Decision log.
- Knowledge base.
- Account registry.
- Subscription registry.
- AI automation register.

## Plugin System

Each plugin should define:

- Required setup tasks.
- Recommended tools.
- Key metrics.
- Stage-specific tasks.
- Stage-specific risks.
- Templates.
- AI prompts.
- Automations.
- Account categories.
- Integration priorities.

## SaaS Founder Plugin

The first plugin should cover:

- Domain and DNS.
- Business email / Google Workspace.
- Password manager / 1Password.
- MFA and access control.
- GitHub organization.
- Hosting, such as Vercel.
- Database/backend, such as Supabase.
- Billing, such as Stripe or Paddle.
- Product analytics.
- Error monitoring.
- Transactional email.
- Support inbox.
- Knowledge base.
- Account and subscription registry.
- Development and deployment workflow.
- Product improvement loop.
- Customer feedback system.

Core SaaS metrics:

- MRR.
- ARR.
- Activation.
- Time to first value.
- Retention.
- Churn.
- Expansion revenue.
- Conversion.
- Gross margin.
- CAC.
- LTV.
- Payback period.
- Infrastructure cost per active customer.
- Support tickets per account.

## MVP Recommendation

Do **not** start with deep integrations or autonomous agents.

Start with:

- Founder onboarding diagnosis.
- Startup profile.
- Stage result with confidence score.
- Evidence gap analysis.
- Riskiest assumption.
- Next milestone.
- Stage-specific task list.
- SaaS plugin checklist.
- Account/subscription registry.
- Weekly founder review.
- Decision log.
- Evidence repository.

Optional early features:

- Interview note summarizer.
- Feedback clustering.
- Experiment templates.
- Landing page checklist.
- Export to Markdown or Notion.

## Market Context

Adjacent tools checked:

- ValidatorAI: startup idea validation and scoring.
- VentureKit: AI business plans, financials, formation/compliance.
- Upmetrics: business planning, financial forecasting, pitch decks.
- FounderPal: AI marketing tools.
- Lindy: horizontal AI work assistant.
- Lovable and Bolt: AI app builders.

Observed gap:

There are many tools for:

- Idea scoring.
- Business plans.
- Pitch decks.
- Website/app building.
- Generic AI automation.

The differentiated product is:

> A persistent, stage-aware startup operating system that connects diagnosis, evidence, tasks, operations, accounts, subscriptions, and business-model plugins.

## Positioning Options

Primary:

> The AI operating system that helps founders know what to validate, what to build, what to set up, and what to ignore.

SaaS wedge:

> An AI Startup OS for SaaS founders that diagnoses your stage, turns uncertainty into experiments, and manages the operational backbone from domain to billing to product improvement.

Short taglines:

- Know where your startup is. Know what to do next.
- A stage-based operating system for founders.
- From idea chaos to evidence-based execution.
- Your AI startup COO, built around validation.
- Stop guessing. Build from evidence.

## Files Created

Main product strategy:

- `AI_Startup_Operating_Framework_Product_Strategy.md`

SaaS-specific operating framework:

- `AI_SaaS_Operating_Framework.md`

SaaS product blueprint and implementation architecture:

- `AI_Startup_OS_SaaS_Product_Blueprint.md`

Fastest prototype build steps:

- `MVP_Build_Steps.md`

Converted image previews from HEIC screenshots:

- `IMG_0897.HEIC.png`
- `IMG_0898.HEIC.png`
- `IMG_0899.HEIC.png`
- `IMG_0900.HEIC.png`
- `IMG_0901.HEIC.png`

Original user-provided images were in:

- `/Users/tudao/Downloads/IMG_0897.HEIC`
- `/Users/tudao/Downloads/IMG_0898.HEIC`
- `/Users/tudao/Downloads/IMG_0899.HEIC`
- `/Users/tudao/Downloads/IMG_0900.HEIC`
- `/Users/tudao/Downloads/IMG_0901.HEIC`

## Recommended Next Session Work

1. Turn the five-stage model and source stack into a concrete scoring rubric.
2. Design the first diagnosis questionnaire.
3. Create the SaaS plugin task library.
4. Define the account/subscription registry schema.
5. Define the first plugin expansion sequence: AI Product, Agency, Marketplace, Ecommerce, Community/Course.
6. Sketch the MVP user flow.
7. Create wireframes or a clickable prototype.
8. Test the diagnosis manually with 10 to 20 SaaS founders.
9. Decide the first paid promise and pricing test.

## Most Important Product Principle

The AI should not just produce advice.

It should maintain a founder's operating context over time:

- Stage.
- Evidence.
- Assumptions.
- Decisions.
- Tasks.
- Accounts.
- Subscriptions.
- Metrics.
- Weekly progress.

That persistent context is the product's real value.
