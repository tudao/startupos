# Design brief — build the AI Startup OS prototype

Instructions for **Claude Design**. Produce an **implementation-ready prototype** of the AI Startup OS,
built in the **real tech stack** (Next.js + React + Tailwind), on-brand with the design system, and driven
by mock data that matches the database.

Read these first, in order:
1. [`design_guide.md`](./design_guide.md) — the locked design system (tokens, components, voice). **Single source of truth for visuals.**
2. [`../technology_guide.md`](../technology_guide.md) — the target tech stack + directory/routes.
3. [`../features.md`](../features.md) — the features and the two role journeys (founder & admin).
4. [`../database/`](../database/) — the database the mock data must match (`schema.sql` + `contracts.json`).

> **The HTML mockups in `mockups/` (e.g. `landing.html`) are visual SAMPLES only** — reference them for
> look-and-feel and to see the tokens applied. **Do not** copy their delivery format (static HTML, Tailwind
> CDN, no build). The prototype is a real Next.js app. This brief overrides MASTER §0's "static HTML + CDN,
> no build" default — that default is for throwaway samples, not this prototype.

---

## 1. Follow the design system (non-negotiable)

- **Obey `MASTER.md` exactly** — especially the core rule (§2: **blue = machine, gold = human**), the tokens
  (§3), the cockpit shell (§4), the component specs (§6), the screen archetypes (§8), voice (§9),
  accessibility (§10), and the **§13 delivery checklist**.
- Use the `mockups/` as the **visual bar** (restraint: light canvas, hairline borders, one accent, calm and
  confident, zero hype) — but build the prototype in the stack below, not as static HTML.
- Page-specific deviations go in `design/pages/<page>.md` and override MASTER for that page only.

## 2. What to build

A runnable prototype of the founder-loop screens + the conversational adviser + the first admin screens —
see the **screen list in §5**. Compose every screen from MASTER §6 components and §8 archetypes, following
the journeys in `../features.md` (Parts B & C).

## 3. Build it in the real tech stack (implementation-ready)

Build a **runnable Next.js 15 (App Router) + React 19 + TypeScript** app, styled with **Tailwind 3 + a custom
CSS token layer** via the normal **PostCSS build** (Tailwind is natively supported by Next.js — install
`tailwindcss postcss autoprefixer`, configure `content`, add the directives to `globals.css`). **Not** the
Tailwind CDN.

- **Tokens → config, once.** Port the MASTER §3/§12 tokens into `tailwind.config.ts` (`theme.extend`) **and**
  CSS variables in `app/globals.css`. Components use token classes/vars only — **no raw hex**.
- **Screens are App Router pages** at the routes in `../technology_guide.md` §8 (e.g. `app/(app)/dashboard/page.tsx`).
  Prefer Server Components for display; `"use client"` only where interaction needs it.
- **Reusable UI as React components** mirroring MASTER §6 — e.g. `AppShell` (sidebar + topbar + stage chip),
  `StageTracker`, `ConfidenceMeter`, `ProvenanceBadge` (the blue/gold pill), `EvidenceRow` + strength ladder,
  `RiskiestAssumptionCallout`, `ChatAdviser`, registry `Table`, `BentoTile`, empty states.
- **Data-driven, never hardcoded.** Every dynamic value comes from `data.js` (§4) — so swapping to Supabase
  queries later is mechanical, not a rebuild.
- **Lift-and-drop.** The `tailwind.config.ts`, `globals.css`, components, and route pages should drop into the
  real app (the `src/` layout in `../technology_guide.md` §8) with minimal change. Keep dependencies to the
  documented stack + `lucide-react` for icons (MASTER §5).
- **Icons:** `lucide-react` (stroked, `currentColor`) — never emoji (MASTER §5).
- **Accessible & responsive** (MASTER §10): semantic `<table>` for registries, `<label htmlFor>`, icon-button
  `aria-label`, visible focus, AA contrast, 1280 / 768 / 375, honor `prefers-reduced-motion`.

**Recommended location:** a self-contained app in `claude-design/prototype/` (`app/` routes mirroring §8,
`components/`, `lib/data.js`, `tailwind.config.ts`, `app/globals.css`) so it runs on its own and ports cleanly.

## 4. Mock data lives in `data.js` and matches the database

- **`data.js`** — a single **ES module** exporting the mock DB (e.g. `export const db = { … }`), **imported**
  by the pages/components (`import { db } from "@/lib/data"`). Plain JS so it later becomes a typed fixture /
  `supabase/seed.sql`. All mock data lives here — never inline in components.
- **Shape mirrors the database exactly.** Reference [`../database/schema.sql`](../database/schema.sql)
  (tables, columns, types, enums) and [`../database/contracts.json`](../database/contracts.json) (wire shapes
  + canonical enum value sets):
  - **One key per table** (snake_case, exact names): `founders`, `startup_profiles`, `knowledge_cards`,
    `diagnosis_questions`, `onboarding_responses`, `diagnoses`, `assumptions`, `evidence_items`,
    `action_plans`, `tasks`, `loop_cycles`, `weekly_reviews`, `decisions`, `accounts`, `subscriptions`,
    `memory_items`, `timeline_events`, `research_reports`.
  - **Exact column names and enum values** from the schema/contracts — e.g. `current_stage:
    'customer_problem_fit'`, `confidence: 0.42` (0–1), `strength: 4` (1–9 ladder), `card_type:
    'stage_definition'`, `decision_type: 'persevere'`, `tasks.status: 'todo'`. Do not invent values.
  - **Real relationships via ids** (`founder_id`, `startup_id`, `action_plan_id`, `riskiest_assumption_id`,
    `linked_assumption_id`, `loop_cycle_id`, …) so component "joins" mirror the real queries.
  - **One coherent demo founder + startup** consistent with MASTER's Evidence Engine reference and the
    `../features.md` journey: a solo SaaS founder in `customer_problem_fit` with a diagnosis (confidence ~0.42),
    2–3 assumptions, several evidence_items across the strength ladder, one `action_plan` + tasks, one open
    `loop_cycle`, a few `timeline_events`, and 1–2 `accounts`. Render every screen meaningfully — and leave
    some areas empty to exercise MASTER's empty states.
  - **Provenance drives blue/gold.** AI-origin rows (`diagnoses`, AI summaries, detected signals, the riskiest
    assumption) render **blue**; human-origin rows (`decisions`, `weekly_reviews`, founder-entered evidence,
    approvals) render **gold** (MASTER §2). Tag rows with `origin: 'ai' | 'human'` where it helps.
- **Why:** because `data.js` matches `schema.sql`, it drops into `supabase/seed.sql` with minimal change and
  every component maps 1:1 to Supabase rows — that is what makes the prototype "ready for implementation."

## 5. Screen list (each = an App Router page; data from `data.js`)

| Screen | Route → page file (`../technology_guide.md` §8) | MASTER archetype | Main `data.js` slices | Role · tier |
|---|---|---|---|---|
| Onboarding diagnosis | `/(app)/onboarding` → `app/(app)/onboarding/page.tsx` (step3) | §8 Onboarding | `diagnosis_questions`, `onboarding_responses` | Founder · MVP |
| Diagnosis result | post-onboarding (step4) | §8 Diagnosis result | `diagnoses`, `assumptions` | Founder · MVP |
| **Cockpit / dashboard** | `/(app)/dashboard` (step5) | §8 Cockpit | `diagnoses`, `assumptions`, `evidence_items`, `action_plans`+`tasks`, `timeline_events`, `accounts` | Founder · MVP |
| Action plan | `/(app)/plan` (step6) | compose §6 | `action_plans`, `tasks`, `assumptions` | Founder · MVP |
| Evidence repository | `/(app)/evidence` (step7) | §8 Evidence repo | `evidence_items`, `assumptions` | Founder · MVP |
| Assumption tracker | step4/7 | §8 Assumption tracker | `assumptions`, `evidence_items` | Founder · MVP |
| Weekly review | `/(app)/review` (step7) | §8 Weekly review | `weekly_reviews`, `decisions`, `evidence_items`, `loop_cycles` | Founder · MVP |
| Decision log | step7 | §8 Decision log | `decisions` | Founder · MVP |
| SaaS setup checklist & registry | `/(app)/registry` | §8 SaaS checklist | `accounts`, `subscriptions` | Founder · MVP |
| **AI adviser** (conversational) | adviser dock + page | §8 AI adviser chat | reads all context | Founder · MVP core |
| Knowledge management | admin | §6 tables + review states | `knowledge_cards`, `diagnosis_questions` | Admin · fast-follow |
| Platform dashboard & analytics | admin | §7 charts | aggregates | Admin · fast-follow |

Build the founder MVP screens first (the loop), then the adviser, then admin. `landing.html` already exists as a sample.

> **The AI adviser is the priority interaction surface** (`../features.md` §A2): an always-available dock plus
> a full page, designed for *convenient conversation* — paste a note → it proposes structured evidence; ask
> "what's next" → it shows the plan. Render messages blue (AI) / gold (founder approval) per MASTER §6.

## 6. Definition of done (MASTER §13 **plus** these)

- [ ] Runs as a **Next.js + Tailwind 3** app via the normal build (`pnpm dev`) — no CDN, no inline `<script>` Tailwind.
- [ ] **Zero hardcoded data in components** — every dynamic value comes from `data.js`.
- [ ] `data.js` table/column names + enum values **match `../database/schema.sql` and `contracts.json` exactly**.
- [ ] Tokens live in `tailwind.config.ts` + `globals.css` (from MASTER §3/§12); **no raw hex** in components.
- [ ] Screens are App Router pages at the §8 routes; reusable UI factored into MASTER §6 components.
- [ ] One coherent demo founder threads across all screens; empty states shown where natural.
- [ ] Blue/gold provenance correct on every AI output and human decision, derived from data origin (§2).
- [ ] Responsive 1280 / 768 / 375; AA contrast; `prefers-reduced-motion` respected.

## 7. References
- Design system: [`MASTER.md`](./MASTER.md) · Visual samples: [`mockups/`](./mockups/)
- Tech stack + routes: [`../technology_guide.md`](../technology_guide.md)
- Features + journeys (founder & admin): [`../features.md`](../features.md)
- Database (data.js must match): [`../database/schema.sql`](../database/schema.sql) · [`../database/contracts.json`](../database/contracts.json) · [`../database/rls.sql`](../database/rls.sql)
