# Step 5 — Founder Dashboard

> Conforms to `step0-foundation/foundation.md` and `step0-foundation/contracts.json`. Deviations or
> shapes the foundation does not pin down are flagged in **§11 Open questions / decisions to confirm**.

The dashboard is the founder's home. It is **not** a generic analytics page. Its single job is to answer
**"What should I focus on next?"** by surfacing the current diagnosis, the riskiest assumption, the active
action plan, the evidence repository, recent activity, and the SaaS operating checklist — and to drive the
founder into the next loop via one clear call-to-action.

---

## Canonical loop-cycle state machine (stated verbatim in steps 5, 6, 7)

```
[step4] Diagnosis produced
    └─ insert diagnoses
    └─ write riskiest_assumption -> assumptions
    └─ OPEN loop_cycles  { status:'active', diagnosis_id:set, action_plan_id:null, opened_at:now }
            │
[step6] Action plan generated (auto, DRAFT) -> founder Accepts -> action_plans.status='active'
    └─ LINK: set loop_cycles.action_plan_id = action_plans.id   ← FK lives on loop_cycles
            │
[step7] Founder executes -> captures evidence_items
            │
[step7] Weekly review CLOSES the loop
    └─ weekly_reviews + decisions + assumption updates + (maybe) startup_profiles.current_stage
    └─ CLOSE active loop_cycle { status:'closed', closed_at:now }
    └─ TRIGGER re-diagnosis (step4) -> OPENS next loop_cycle -> back to [step6]
```

The dashboard **reads** the *active* loop cycle (the single `loop_cycles` row with `status='active'`) and
everything hanging off it. It does not mutate the cycle; it is the surface that launches the steps that do.

---

## 1. Objective & scope

### Objective
Render a focus-first home screen that lets a founder, in one glance, see where they are, what is weakest,
what to prove next, and take the single next action that advances the loop.

### In scope (the required sections, from the original doc)
1. **Current stage** — from the latest `DiagnosisResult` of the active cycle.
2. **Confidence score** — `diagnoses.confidence` + `confidence_rationale`.
3. **Weakest evidence** — `diagnoses.weakest_evidence`.
4. **Riskiest assumption** — the high-risk `assumptions` row (links to its evidence).
5. **Current action plan** — the active `action_plans` row + its `tasks` (read-mostly; status toggles in
   step7).
6. **Evidence repository** — recent `evidence_items` with type + strength.
7. **Recent timeline events** — latest `timeline_events`.
8. **SaaS setup checklist** — driven by the `accounts`/`subscriptions` registry (seeded from onboarding
   Q9), rendered against the canonical SaaS module list.
- Plus a persistent **primary CTA** that routes the founder into the next loop step, and a **"do not do
  yet"** strip from the diagnosis (keeps the founder honest).

### Explicitly NOT in scope
- Computing the diagnosis (step4), generating/accepting plans (step6), or capturing evidence / running the
  weekly review (step7). The dashboard links into those; it does not own those mutations.
- A metrics/analytics product (MRR charts, cohort graphs). Out of MVP scope by design.
- The account-registry **editor** UI (full CRUD of `accounts`/`subscriptions`). The dashboard renders the
  checklist read-only with an "Add/Manage accounts" link; the editor is a thin follow-on (§11).
- Chat adviser, daily greeting, research workspace (later MVPs).

---

## 2. Dependencies & unblocks

### Requires
- **step1** — tables and RLS: `startup_profiles`, `diagnoses`, `assumptions`, `action_plans`, `tasks`,
  `evidence_items`, `timeline_events`, `loop_cycles`, `accounts`, `subscriptions`, `knowledge_cards`.
- **step3/step4** — onboarding + a diagnosis must have run for the dashboard to be "populated"; otherwise
  it shows the **no-diagnosis-yet** state.
- **step6** — to populate the "Current action plan" section.
- **step2** — `saas_ops` cards supply the canonical SaaS module definitions for the checklist.

### Unblocks
- It is the launch pad for **step6** (review/accept plan) and **step7** (capture evidence, weekly review)
  via its CTAs. It is where the founder "lands" after each loop transition.

---

## 3. Database design (read-only)

No schema changes. The dashboard **reads**; all shapes come from the foundation. One **server-side data
loader** (`getDashboardData(startupId)`) runs the queries below with RLS-safe scoping (resolve
`auth.uid()` → `startup_profiles`; never trust a client `startupId`).

| Dashboard section | Source table(s) / contract | Query |
|---|---|---|
| Current stage | `diagnoses` (`current_stage`) / `DiagnosisResult` | latest diagnosis for the active `loop_cycles.diagnosis_id` |
| Confidence score | `diagnoses.confidence`, `confidence_rationale` | same row |
| Weakest evidence | `diagnoses.weakest_evidence` | same row |
| "Do not do yet" strip | `diagnoses.do_not_do_yet[]` | same row |
| Riskiest assumption | `assumptions` (`risk_level='high'`) / `Assumption` | the high-risk assumption tied to this diagnosis; join `linked_evidence_ids` for count |
| Current action plan | `action_plans` (`status='active'`) + `tasks` / `ActionPlanTask` | active plan for the startup + its tasks ordered by created_at |
| Evidence repository | `evidence_items` / `EvidenceItem` | latest ~8 by `captured_at desc`, with total count |
| Recent timeline | `timeline_events` | latest ~10 by `created_at desc` |
| SaaS setup checklist | `accounts` (+ `subscriptions`) joined to canonical module list | all `accounts` for the startup, grouped by `category`; `subscriptions` for cost/renewal badges |
| Loop context | `loop_cycles` (`status='active'`) | the active cycle; null ⇒ no-diagnosis-yet state |

**SaaS checklist data model (important):** the checklist's *rows* are the **canonical SaaS module list**
(domain & DNS, business email, password manager + MFA, GitHub org, hosting, database/backend, auth,
billing, product analytics, error monitoring, transactional email, support inbox, knowledge base,
legal/admin, account registry, subscription registry, release workflow, customer feedback). Each module is
matched against the founder's `accounts` rows by `category` (and `vendor`). A module is:
- **Set up** — ≥1 matching `accounts` row exists.
- **Needs attention** — a matching account exists but `mfa_enabled=false` for a security-relevant module,
  or `renewal_date` is within 30 days, or `criticality='high'` with missing owner.
- **Missing** — no matching account row.

The canonical module list + which modules are "security-relevant" come from `saas_ops` knowledge cards
(seeded in step2), so the list is content-driven, not hardcoded. Onboarding **Q9 ("What tools and
accounts have you set up?")** is what seeds the initial `accounts` rows (parsed during onboarding/step3);
the dashboard simply reflects that registry. (Exact module→category mapping confirmed in §11.)

### Indexes assumed (from step1, used here)
`diagnoses(startup_id, created_at)`, `assumptions(startup_id, risk_level)`,
`action_plans(startup_id, status)`, `tasks(action_plan_id)`, `evidence_items(startup_id, captured_at)`,
`timeline_events(startup_id, created_at)`, `accounts(startup_id, category)`,
`loop_cycles(startup_id, status)`.

---

## 4. API / server design

The dashboard is a **Server Component** that calls one loader; it does not need its own route handler for
reads. Mutations belong to steps 6/7.

### `getDashboardData(startupId): Promise<DashboardData>` (server-only)
- Resolve and assert ownership (`auth.uid()` → `startup_profiles`); 403 if mismatched.
- Find the active `loop_cycles` row. If none → return `{ hasDiagnosis:false }` (drives the empty state).
- Otherwise run the section queries (above) in parallel and assemble:

```ts
type DashboardData = {
  hasDiagnosis: boolean;
  startup: { id, name, one_liner, current_stage };
  diagnosis: DiagnosisResult | null;
  riskiestAssumption: (Assumption & { evidenceCount: number }) | null;
  actionPlan: (ActionPlan & { tasks: ActionPlanTask[] }) | null; // active plan; may be null if not yet generated/accepted
  evidence: { items: EvidenceItem[]; total: number };
  timeline: TimelineEvent[];
  saasChecklist: SaasModuleStatus[];   // canonical modules x account match
};
```
- Per-section error isolation: if one query fails, return that section as `error` and still render the
  rest (the dashboard degrades gracefully rather than blanking out).

No AI call here. (See §6.)

---

## 5. UI design

### Route & layout
`app/(app)/dashboard/page.tsx` (Server Component) → renders a responsive grid of cards. A focus rail runs
across the top; supporting sections fill the body.

### Component tree
```
<DashboardPage>
  <FocusBar>                          // sticky top — the "what to focus on next" answer
    ├─ <StageBadge>                   // current stage (label + 5-step progress map)
    ├─ <ConfidenceMeter>             // confidence 0..1 as a dial + rationale tooltip
    └─ <PrimaryCTA>                  // the single next action (see CTA logic below)
  <FocusGrid>
    ├─ <RiskiestAssumptionCard>       // statement, category, risk, evidenceCount; "Test this" link
    ├─ <WeakestEvidenceCard>          // diagnoses.weakest_evidence; "Add evidence" link
    └─ <DoNotDoYetCard>               // diagnoses.do_not_do_yet[] (keeps founder honest)
  <ActionPlanSection>                 // current action plan
    ├─ <PlanHeader>                   // stage chip + plan summary + status badge
    ├─ <TaskList> (read-mostly)
    │    └─ <TaskRow> × N             // title, timebox, status pill; status toggle => step7
    └─ <PlanFooterCTA>                // "Capture evidence" / "Review & accept plan"
  <TwoColumn>
    ├─ <EvidenceRepository>           // recent evidence
    │    ├─ <EvidenceRow> × ~8        // type icon, strength (1–9) chip, snippet, captured_at
    │    └─ <ViewAllEvidenceLink> + <AddEvidenceButton>
    └─ <TimelineFeed>                 // recent timeline events (diagnosed / plan generated / evidence added / review completed)
  <SaasChecklistSection>
    ├─ <ChecklistGroup> × category    // e.g. Identity, Infra, Billing, Analytics, Ops
    │    └─ <ModuleRow> × module      // module name, status pill (set up / needs attention / missing), vendor, renewal/cost badge
    └─ <ManageAccountsLink>           // -> accounts editor (follow-on)
```

### Primary CTA logic (drives the next loop)
The single most important element. Computed from loop state:

| Loop state | Primary CTA | Routes to |
|---|---|---|
| No diagnosis / no active cycle | **Start your diagnosis** | step3/4 onboarding |
| Active cycle, no plan yet (or plan still `draft`) | **Review your action plan** | step6 plan review |
| Active plan, < expected evidence for the week | **Capture this week's evidence** | step7 evidence capture (prefilled from a task's `evidence_to_collect`) |
| Active plan, evidence present, week elapsed | **Run your weekly review** | step7 weekly review |
| Weekly review just completed (cycle closing / re-diagnosing) | **See your updated diagnosis** | step4 result → loops to "Review your action plan" |

Secondary CTAs live on each card ("Test this", "Add evidence") but only one **primary** CTA shows at a
time, so the founder is never given a wall of equal choices.

### UI states (every section)
| State | When | Behavior |
|---|---|---|
| **No diagnosis yet** | `hasDiagnosis=false` (no active cycle) | Full-screen welcome: short value line + **Start your diagnosis** CTA. Other sections render as locked/placeholder cards with one-line explanations. |
| **Loading** | initial server render / streamed sections | Skeleton cards per section (Suspense boundaries so the focus bar paints first); no layout shift. |
| **Populated** | active cycle with data | All sections render with real data; primary CTA per the table above. |
| **Partial / section error** | one loader query failed | That card shows an inline "Couldn't load this — Retry" while siblings render normally. |
| **Plan pending** | active cycle but plan is `draft`/absent | Action plan section shows "Your plan is being prepared / ready to review" with the **Review your action plan** CTA. |
| **Empty evidence** | active cycle, zero `evidence_items` | Evidence card shows "No evidence yet — your action plan tells you what to collect" + **Add evidence**. |
| **Empty registry** | active cycle, zero `accounts` | SaaS checklist shows all modules as **Missing** with a "Set up your operating stack" nudge + **Add accounts**. |

### Responsive notes
- **Desktop (≥1280px):** 3-column focus grid; action plan full-width; evidence + timeline as a 2-col row;
  SaaS checklist in category columns.
- **Tablet (768–1279px):** focus grid collapses to 2 columns; evidence/timeline stack; checklist 2-col.
- **Mobile (<768px):** single column, ordered by priority — **FocusBar → PrimaryCTA → Riskiest assumption
  → Action plan → Evidence → Timeline → SaaS checklist**. FocusBar stays sticky; the primary CTA becomes a
  sticky bottom button so "what to do next" is always reachable. The 5-step stage map compresses to a dot
  progress indicator.

### Accessibility / honesty
- Confidence and strength are shown as numbers **and** labels (never color-only), so weak evidence reads as
  weak. The "do not do yet" strip is always visible when present (a foundation guardrail, §0.9).

---

## 6. AI / prompt design

**N/A — the dashboard renders the step4 `DiagnosisResult` and other persisted rows; it makes no model
call.** All AI happens upstream (step4 diagnosis, step6 plan, step7 review). This section is intentionally
retained per the template and marked not-applicable so the omission is explicit. (If a future "daily
greeting" is added it would be a separate, cached Sonnet call — out of MVP scope.)

---

## 7. Acceptance criteria

1. With an active loop cycle, the dashboard renders **all eight** required sections (current stage,
   confidence, weakest evidence, riskiest assumption, current action plan, evidence repository, recent
   timeline, SaaS checklist) with real data from the correct tables.
2. With **no** diagnosis (no active cycle), the dashboard shows the no-diagnosis-yet state and a single
   **Start your diagnosis** CTA — never a broken/blank grid.
3. Exactly **one primary CTA** is shown, and it matches the loop-state table in §5.
4. The **riskiest assumption** card shows the high-risk `assumptions` statement and its linked-evidence
   count, and links to capture evidence against it.
5. The **current action plan** section shows the **active** plan's tasks (not a draft), with each task's
   title, timebox, and status.
6. The **SaaS checklist** lists the canonical modules, marks each set-up / needs-attention / missing based
   on the `accounts` registry, and shows renewal/cost badges from `subscriptions` where present.
7. Confidence (0–1) and evidence strength (1–9) are displayed as numbers + labels (not color-only).
8. A failure in one section's query degrades only that card; the rest of the dashboard still renders.
9. RLS holds: a founder only ever sees their own startup's data; a forged `startupId` yields 403/empty.

### Definition of done (loop slice)
After completing a diagnosis (step4) and accepting a plan (step6), the founder lands on the dashboard,
sees their stage/assumption/plan, and the primary CTA pushes them to capture evidence (step7) — the loop
visibly continues from this screen.

---

## 8. Test plan

### Manual
1. **No diagnosis:** new founder → dashboard shows welcome + Start diagnosis only.
2. **Post-diagnosis, draft plan:** action plan section shows "Review your action plan"; primary CTA
   matches.
3. **Active plan, no evidence:** primary CTA = "Capture this week's evidence"; evidence card empty state.
4. **With evidence + elapsed week:** primary CTA = "Run your weekly review".
5. **SaaS checklist:** seed 3 `accounts` (e.g. Vercel hosting, Stripe billing, Google Workspace email) →
   those modules show "set up"; toggle `mfa_enabled=false` on the password-manager module → "needs
   attention"; remaining modules show "missing".
6. **Section error:** force the evidence query to throw → only that card shows Retry; others render.
7. **Responsive:** verify the mobile order + sticky CTA.

### Automated
- **Loader unit tests:** with fixtures for each loop state, assert `getDashboardData` returns the right
  shape and `hasDiagnosis` flag; assert ownership check rejects a foreign `startupId`.
- **Checklist mapping test:** given a set of `accounts` rows + the canonical module list, assert the
  computed status per module (set up / needs attention / missing).
- **CTA logic test:** table-driven test over the loop-state → CTA matrix.
- **RLS/integration:** authenticated as founder A, attempt to load founder B's dashboard → no rows.

---

## 9. Risks & edge cases

- **Active plan is still a draft.** The dashboard must not render a draft as the "current plan"; show the
  review CTA instead (only `status='active'` plans render as the live plan).
- **Multiple diagnoses.** Always bind to the *active cycle's* `diagnosis_id`, not merely "latest
  diagnosis", to avoid showing a stage from an old cycle mid-transition.
- **No high-risk assumption row.** If step4 didn't write one (data gap), the riskiest-assumption card
  shows a graceful "No assumption recorded — re-run diagnosis" rather than crashing.
- **Empty/edge SaaS registry.** Zero accounts → all-missing checklist (a valid early state, not an error).
- **Stale checklist after onboarding parse.** If Q9 parsing produced no accounts, the checklist nudges the
  founder to add them; never blocks the dashboard.
- **Cycle transition window.** While the weekly review is closing one cycle and re-diagnosis opens the
  next, there may briefly be no `status='active'` cycle. Treat this as a "re-diagnosing…" state, not the
  empty state (§11).
- **Long content.** `confidence_rationale` / `weakest_evidence` can be long; truncate with expand.

---

## 10. Effort & sub-task sequencing

1. **Data loader** — `getDashboardData` with ownership check, active-cycle lookup, parallel section
   queries, per-section error isolation.
2. **Checklist mapper** — canonical module list (from `saas_ops` cards) × `accounts` → `SaasModuleStatus`.
3. **Layout shell** — `DashboardPage` grid + Suspense boundaries + skeletons.
4. **Focus bar** — `StageBadge` (stage map), `ConfidenceMeter`, `PrimaryCTA` (loop-state matrix).
5. **Focus grid** — riskiest assumption, weakest evidence, do-not-do-yet cards.
6. **Action plan section** — header + read-mostly task list + footer CTA (status toggles delegated to
   step7).
7. **Evidence + timeline** — repository list + timeline feed + add/view-all links.
8. **SaaS checklist** — grouped module rows with status pills + renewal/cost badges + manage link.
9. **States + responsive** — no-diagnosis / loading / partial-error / empty variants; mobile order + sticky
   CTA.
10. **Tests** — loader, checklist mapping, CTA matrix, RLS.

---

## 11. Open questions / decisions to confirm

1. **SaaS module → account category mapping.** The canonical module list and which modules are
   "security-relevant" should come from `saas_ops` cards (step2). Confirm the exact `accounts.category`
   vocabulary so the mapper is deterministic (e.g. `identity|infra|billing|analytics|ops|legal`).
2. **Accounts editor scope.** The dashboard renders the checklist read-only. Confirm whether a minimal
   add/edit accounts UI ships in MVP (recommended as a thin follow-on) or whether Q9 parsing is the only
   write path for `accounts` initially.
3. **"Active plan" definition (cross-step with step6).** Dashboard treats only `action_plans.status
   ='active'` as the live plan and `draft` as "review me". This depends on step6/step1 finalizing the
   `action_plans.status` enum (`draft|active|completed|archived`).
4. **Cycle-transition state.** Confirm how the dashboard should render the brief window when the old cycle
   is closed but the new diagnosis hasn't opened the next cycle: proposed "re-diagnosing…" interstitial,
   not the empty state.
5. **"Week elapsed" trigger for the weekly-review CTA.** Define how the dashboard knows a week passed —
   proposed: compare `loop_cycles.opened_at` (or last `weekly_reviews.week_of`) to now (e.g. ≥7 days).
   Confirm the rule.
6. **Evidence count source for the assumption card.** Use `assumptions.linked_evidence_ids.length`, or a
   live count of `evidence_items WHERE linked_assumption_id = ...`? Recommend the live count to avoid drift.
