# Technology Guide

The authoritative technology stack for building the AI Startup Operating Framework (SaaS plugin MVP).

**Source of truth for the stack:** this project deliberately reuses the same stack as the
[`calibr`](file:///Users/tudao/Documents/GitHub/calibr/docs/architecture.md) codebase
(`calibr/docs/architecture.md`). Where the two differ, this guide notes it explicitly (§10).
This guide covers **technology only** (frontend, backend, data, AI, infra). Visual/UX design
(typography, color, layout, components) belongs in a separate design-system file in this folder.

Related: the build plans in [`/steps`](../steps/README.md), especially
[`steps/step0-foundation/foundation.md`](../steps/step0-foundation/foundation.md) (decisions, schema,
contracts) and `reconciliation.md`.

---

## 1. Stack at a glance

| Layer | Choice | Notes |
|---|---|---|
| Framework | **Next.js 15** (App Router), Turbopack in dev (`next dev --turbopack`) | Server + Route Handlers for APIs |
| UI | **React 19**, server + client components | custom CSS design system (`globals.css`) + **Tailwind 3** |
| Language | **TypeScript** (strict) | snake_case in DB, camelCase in TS |
| Data | **Supabase** — Postgres, Auth (email/password), **`@supabase/ssr`** cookie sessions | RLS on every founder-owned table |
| AI | **`@anthropic-ai/sdk`** (`claude-*`) — forced **tool-use** for structured output | OpenAI SDK is in the reference stack but **not required here** (no audio/transcription) — see §5 |
| Validation | **zod** | request bodies **and** model output |
| Hosting | **Vercel** | preview + production |
| Package manager | **pnpm** | |
| Tests | **vitest** (`pnpm test`) | pure guards + validation + zod schemas |

Available as dependencies but **not load-bearing** (use only if a real need appears, mirroring calibr):
`@tanstack/react-query` (fetch via context/server first) and `lucide-react` (icons).

---

## 2. Frontend

- **Next.js 15 App Router + React 19.** Prefer **Server Components** for data display; drop to
  **Client Components** (`"use client"`) only for interactivity (forms, the onboarding flow, optimistic
  task/evidence updates).
- **Styling:** a custom CSS design system in `globals.css` plus **Tailwind 3** utilities. (This guide does
  not define the visual language — that is the design-system file. Here we only fix the *mechanism*: CSS
  variables/tokens in `globals.css`, Tailwind for layout/spacing.)
- **No component-library lock-in.** Build small, owned components. `lucide-react` is available for icons.
- **Data flow:** read through Server Components / scoped API routes. A client-side store/context is
  acceptable for an interactive app shell (the founder dashboard), but server reads are the default —
  do not hide missing DB state behind mock data.

## 3. Backend / API

- **Route Handlers** under `src/app/api/**`, all **`export const runtime = 'nodejs'`** (the Anthropic SDK
  and the service-role key must never reach the Edge runtime or the client bundle).
- **Response shape:** `{ data, error }`. Validate every input and every LLM output with **zod** before use
  or persistence (foundation §0.9).
- **Two Supabase clients** (the central backend pattern, from calibr):
  - **Browser client** uses the **anon key** and is constrained by **RLS**.
  - **Server/service-role client** (`SUPABASE_SERVICE_ROLE_KEY`) is used inside Route Handlers for AI
    writes and scoped reads. It **bypasses RLS**, so **the route handler is the real authorization gate** —
    it must derive `startup_id` from the authenticated founder and verify ownership before any write
    (never trust a client-supplied id). RLS is the backstop for the anon/client path.
- **Structured AI output:** call Claude with **forced tool-use** / a JSON tool `input_schema`, then validate
  the result with the matching zod schema. Numeric bounds (e.g. `confidence` 0..1, evidence `strength` 1..9)
  are enforced in **zod**, not the tool schema (structured outputs strip `minimum`/`maximum`) — see
  `steps/step4/diagnosis-output.schema.json`.

## 4. Data layer

- **Supabase Postgres.** Schema and policies already drafted in
  [`steps/step1/schema.sql`](../steps/step1/schema.sql) (18 tables) and
  [`steps/step1/rls.sql`](../steps/step1/rls.sql) (RLS on all). Ship them as timestamped
  **`supabase/migrations/`** files.
- **Seed** the global content (`knowledge_cards`, `diagnosis_questions`) via `supabase/seed.sql` (step2).
- **Tenancy:** `founders` (1:1 with `auth.users`) → `startup_profiles` (the tenant root). Every founder-owned
  table carries `startup_id` and an RLS policy `private.owns_startup(startup_id)`.
- **Generated DB types:** `pnpm db:types` → `src/lib/supabase/types.ts`; keep app types aligned with
  [`steps/step0-foundation/contracts.json`](../steps/step0-foundation/contracts.json).

## 5. AI layer

- **`@anthropic-ai/sdk`**, Claude models, **forced tool-use** for structured output (the same technique
  calibr uses for graders).
- **Model tiers** (foundation §0.2 — confirm current IDs at build time):
  - Diagnosis & weekly review (quality-critical, low volume): **Claude Opus** (`claude-opus-4-8`).
  - Extraction / summarization / clustering (high volume): **Claude Sonnet** (`claude-sonnet-4-6`).
- **Pattern, reused across steps 4/6/7/8:** retrieve knowledge cards → build context → call Claude with a
  JSON tool schema → **zod-validate** → deterministic guardrail post-check → persist. At ~50 cards there is
  **no vector search** (filter by `card_type`); add `pgvector` only when the library grows (foundation §0.3).
- **OpenAI SDK:** present in the reference (calibr) stack for **Whisper audio transcription** and secondary
  graders. **startupos has no audio**, so OpenAI is **not part of the MVP**. Keep the AI client behind a thin
  `lib/ai/client.ts` seam so a second provider could be added later without touching call sites.

## 6. Secrets & environment

Server-only secrets never enter the client bundle (Route Handlers are `runtime = 'nodejs'`):

```
NEXT_PUBLIC_SUPABASE_URL=          # client-safe
NEXT_PUBLIC_SUPABASE_ANON_KEY=     # client-safe (RLS-constrained)
SUPABASE_SERVICE_ROLE_KEY=         # server-only
ANTHROPIC_API_KEY=                 # server-only
```

The browser only ever uses the anon key. AI calls and privileged writes go through API routes.

## 7. Auth & authorization

- **Login:** email/password via `supabase.auth.signInWithPassword`; cookie session via **`@supabase/ssr`**.
- **Identity:** `auth.users` → `public.founders` (id = `auth.uid()`), created by the `handle_new_user`
  trigger (step1). A founder owns one or more `startup_profiles`.
- **Route protection:** `src/middleware.ts` gates the authenticated app (e.g. `/dashboard`, `/onboarding`,
  `/plan`, `/evidence`, `/review`); unauthenticated → `/login`, authenticated on `/login` → app.
- **Scoped routes:** server routes use the service-role client but **filter every read and verify ownership
  on every write** by the resolved founder's `startup_id`. A shared `lib/api-auth.ts` (`requireUser()`)
  fails closed in production.

## 8. Directory layout (adapted to startupos)

```
src/
  app/
    layout.tsx                     # root layout (fonts, providers)
    page.tsx                       # marketing / landing
    login/page.tsx  signup/page.tsx
    auth/callback/route.ts
    (app)/                         # authenticated founder app (middleware-gated)
      onboarding/page.tsx          # step3 — diagnosis intake (11 questions)
      dashboard/page.tsx           # step5 — "what should I focus on next?"
      plan/page.tsx                # step6 — action plan + tasks
      evidence/page.tsx            # step7 — evidence capture
      review/page.tsx              # step7 — weekly review (closes the loop)
      registry/page.tsx            # accounts/subscriptions (SaaS checklist)
      research/page.tsx            # step8 — deferrable
    api/
      onboarding/{draft,submit}/route.ts   # step3
      diagnose/route.ts                     # step4 (POST /api/diagnose)
      action-plan/route.ts                  # step6
      evidence/route.ts  review/route.ts    # step7
      research/route.ts                     # step8
  lib/
    types.ts                       # domain types (mirror contracts.json)
    schemas.ts                     # zod schemas, shared client/server (mirror contracts.json)
    api-auth.ts                    # requireUser / ownership guards
    knowledge.ts                   # knowledge-card retrieval (filter by card_type)
    supabase/
      client.ts                    # browser client (anon)
      server.ts                    # SSR client + service-role admin client
      types.ts                     # generated DB types (pnpm db:types)
    ai/
      client.ts                    # Anthropic singleton + model helpers
      diagnose/                    # step4: prompt, tool schema, guardrails, pipeline
      action-plan/                 # step6: prompt + schema
      research/                    # step8: prompt + schema
  middleware.ts                    # auth gate
supabase/
  migrations/                      # step1 schema.sql + rls.sql as timestamped migrations
  seed.sql                         # step2 knowledge_cards + diagnosis_questions
eval/
  diagnosis/                       # golden founder profiles for diagnosis-quality eval (step4)
claude-design/                     # design guides (this folder)
docs/                              # optional longer-form docs
```

## 9. Testing & tooling

- **vitest** (`pnpm test`) for pure guards, zod schemas, and the deterministic diagnosis **guardrail**
  functions and **signals** recompute (step3/step4) — the highest-leverage units to test.
- **Eval harness** for diagnosis quality: a small set of hand-labeled founder profiles with expected
  stage/signals (step4 plan §ten/eval). Run before trusting the diagnosis.
- Type-check + lint in CI; Vercel preview deploys per PR.

## 10. Deltas vs `steps/step0-foundation/foundation.md` (alignment)

This guide adopts calibr's stack; that **refines** a few choices the foundation left looser. Where they
differ, **this guide wins** and the foundation should be read through these:

| Topic | foundation §0.2 said | This guide (authoritative) |
|---|---|---|
| Auth method | "email magic link to start" | **email/password** via `supabase.auth.signInWithPassword` + `@supabase/ssr` |
| Styling | "Tailwind + shadcn/ui acceptable" | custom CSS design system (`globals.css`) + **Tailwind 3**, owned components (no shadcn lock-in) |
| Framework version | "Next.js (App Router)" | **Next.js 15** + **React 19**, Turbopack in dev |
| Package manager | (unspecified) | **pnpm** |
| Sessions | (unspecified) | cookie-based via **`@supabase/ssr`** |

Everything else (Supabase Postgres + RLS, Claude via `@anthropic-ai/sdk` with tool-use, zod, the
retrieve→Claude→validate→guardrail→persist pipeline, server-only secrets, the 18-table schema and
contracts) is unchanged and consistent across both documents.

> If you want, the foundation §0.2 table can be updated to point here so there is a single stack statement.

## 11. Conventions (carried from foundation §0.9)

- snake_case in the DB, camelCase in TS, kebab-case for files.
- Every schema change is a Supabase migration; production state is reproducible from `supabase/migrations`.
- Validate all inputs and all LLM outputs with zod; never persist unvalidated model text.
- AI guardrails: never present weak evidence as strong; always include "what not to do yet"; keep the final
  stage decision founder-reviewable.
- IP rule: all knowledge content is original language; do not reproduce third-party book wording or diagrams.
