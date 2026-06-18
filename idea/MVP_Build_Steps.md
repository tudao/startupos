# MVP Build Steps

Date: 2026-06-18

This is the fastest path to get the AI Startup OS prototype running on Vercel and Supabase.

## 1. Create The Supabase Schema

Start with the minimum tables needed to support one complete founder loop.

Recommended tables:

- `startup_profiles`
- `knowledge_cards`
- `diagnosis_questions`
- `diagnoses`
- `assumptions`
- `evidence_items`
- `research_reports`
- `action_plans`
- `tasks`
- `loop_cycles`
- `memory_items`
- `timeline_events`

The goal is not to design the perfect database yet. The goal is to make the founder journey persistent from the first prototype.

## 2. Seed The First 50 Knowledge Cards

Create a small original knowledge pack instead of copying book content.

Recommended first pack:

- 5 stage definition cards.
- 5 stage gate cards.
- 9 evidence strength cards.
- 10 customer interview rule cards.
- 10 warning rule cards.
- 6 SaaS setup or operating cards.
- 5 action-plan template cards.

Each card should include:

- Title.
- Stage.
- Principle.
- Diagnostic rule.
- Required evidence.
- Anti-pattern.
- Suggested actions.
- Source notes.
- Expert review status.

## 3. Build The Onboarding Diagnosis Form Or Chat

The first user experience should collect enough context to diagnose the founder's current stage.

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
10. What is your biggest uncertainty?
11. What constraints do you have?

Store both the raw answers and the extracted structured context.

## 4. Build The Diagnosis API Route

The diagnosis API should:

1. Read the founder's onboarding answers.
2. Extract structured startup context.
3. Retrieve relevant knowledge cards.
4. Score the startup against the stage gates.
5. Generate a diagnosis result.
6. Save the diagnosis and timeline event.

The output should include:

- Current stage.
- Confidence score.
- Weakest evidence.
- Riskiest assumption.
- Next milestone.
- What to do next.
- What not to do yet.

## 5. Build The Founder Dashboard

The dashboard should show the founder where they are and what matters now.

Minimum dashboard sections:

- Current stage.
- Confidence score.
- Weakest evidence.
- Riskiest assumption.
- Current action plan.
- Evidence repository.
- Recent timeline events.
- SaaS setup checklist.

Avoid turning the dashboard into a generic analytics page. It should answer: "What should I focus on next?"

## 6. Build The Action Plan Generator

An action plan should be tied to the current stage and riskiest assumption.

Each task should include:

- Title.
- Why it matters.
- Stage.
- Assumption tested.
- Success criteria.
- Evidence to collect.
- Timebox.
- Status.

Example:

```text
Task: Interview 10 solo SaaS founders
Assumption: Solo founders feel enough pain around startup operating chaos to seek a tool.
Success criteria: At least 6/10 describe the pain unprompted; at least 3 have tried a workaround.
Evidence: Interview notes, pain quotes, current tools, willingness-to-pay signal.
Timebox: 7 days.
```

## 7. Build Evidence Capture And Weekly Review

Founders need to record what happened after they execute the plan.

Evidence capture should support:

- Interview notes.
- Customer quotes.
- Metrics.
- Campaign results.
- Payment or preorder signals.
- Prototype feedback.
- Founder observations.

Weekly review should ask:

- What did you do this week?
- What evidence did you collect?
- What surprised you?
- Which assumption became stronger?
- Which assumption became weaker?
- What decision should be made?
- What should happen next?

The review should update the startup profile, assumptions, evidence items, and next action plan.

## 8. Build A Basic Research Report Generator

Start with structured research reports, not a fully autonomous research agent.

Supported research types:

- Market map.
- Customer segment research.
- Competitor research.
- Pricing research.
- Channel research.
- Technical feasibility research.

Every report should include:

- Research question.
- Key findings.
- Source list.
- Confidence level.
- Contradictions or unknowns.
- Implications for this startup.
- Recommended next action.
- Proposed memory updates.

Research should always feed back into the operating system as assumptions, evidence, tasks, or decisions.

## First Working Loop

The prototype is useful once this loop works:

```text
Founder answers diagnosis
-> AI returns stage and action plan
-> Founder adds evidence
-> AI reviews evidence
-> Next action plan appears
```

Do not build deep integrations, autonomous agents, billing, or a large content library before this loop works.
