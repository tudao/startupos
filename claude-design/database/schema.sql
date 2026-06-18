-- =============================================================================
-- AI Startup Operating Framework — Step 1: Canonical Schema (DDL)
-- =============================================================================
-- Authoritative shape: foundation.md §0.4 + contracts.json.
-- This file contains ONLY structure: extensions, schemas, helper functions,
-- domains, tables, constraints, and indexes. RLS lives in rls.sql. Seed data
-- (knowledge_cards, diagnosis_questions) lives in step2 / its own seed file.
--
-- Decision log (see plan.md §3 and §11):
--   * Enum strategy: TEXT + CHECK constraints (NOT native Postgres enums).
--     Rationale: native enums cannot DROP/RENAME values and `ALTER TYPE ADD
--     VALUE` has transaction caveats; this MVP's vocabularies (card_type,
--     decision_type, evidence type, statuses) are still evolving. CHECK lists
--     are altered with a one-line migration. The canonical value sets are
--     fixed by contracts.json; CHECK just enforces them.
--   * Arrays: string lists use TEXT[]; id lists use UUID[] with NO FK
--     (Postgres cannot FK-constrain array elements — integrity is enforced in
--     the application layer / zod). This resolves the assumptions<->evidence
--     circular reference.
--   * `tasks` is denormalized with `startup_id` (in addition to its
--     action_plan_id owner) so every founder-owned table shares ONE uniform
--     RLS predicate and one index shape.
--   * Idempotent seeding: knowledge_cards and diagnosis_questions carry a
--     stable, human-authored UNIQUE `slug` so the step2 loader can UPSERT
--     re-runnably (ON CONFLICT (slug)).
--
-- Ordering is FK-correct: extensions -> schema -> helpers -> identity ->
-- global content -> profile -> diagnosis/context -> action/loop -> registry ->
-- memory/timeline -> research.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 0. Extensions
-- -----------------------------------------------------------------------------
-- pgcrypto provides gen_random_uuid(). (Supabase ships it; create if absent.)
create extension if not exists pgcrypto;

-- NOTE: pgvector is intentionally NOT enabled. foundation §0.3 — at ~50 cards
-- we filter by card_type, no vector search. Add `vector` only when the card
-- library grows into the hundreds (future migration, not step1).

-- -----------------------------------------------------------------------------
-- 1. Private schema for SECURITY DEFINER helpers (never exposed via PostgREST)
-- -----------------------------------------------------------------------------
-- The schema is created here; the owns_startup() helper itself is defined at the
-- END of §2, AFTER startup_profiles exists. Reason: a LANGUAGE sql function has
-- its body validated at CREATE time (check_function_bodies = on, the Supabase
-- default), so it cannot reference a table that does not yet exist. (plpgsql
-- defers body validation, which is why the plpgsql helpers below are fine.)
create schema if not exists private;

-- -----------------------------------------------------------------------------
-- 2. Identity & ownership
-- -----------------------------------------------------------------------------

-- 2.1 founders — 1:1 with auth.users. id IS the auth uid (no separate PK).
create table public.founders (
  id            uuid primary key references auth.users (id) on delete cascade,
  email         text not null,
  display_name  text,
  created_at    timestamptz not null default now()
);

comment on table public.founders is
  '1:1 profile for an authenticated user. id = auth.users.id. Populated by the handle_new_user trigger on signup.';

-- 2.2 startup_profiles — a founder''s startup (the tenant root for RLS).
create table public.startup_profiles (
  id              uuid primary key default gen_random_uuid(),
  founder_id      uuid not null references public.founders (id) on delete cascade,
  name            text not null,
  one_liner       text,
  business_model  text not null default 'saas',
  icp             text,                       -- ideal customer profile (free text in MVP)
  problem         text,
  current_stage   text
                    check (current_stage in (
                      'idea_verification', 'customer_problem_fit', 'problem_solution_fit',
                      'product_market_fit', 'transition_to_scale'
                    )),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create index startup_profiles_founder_id_idx on public.startup_profiles (founder_id);

-- Ownership helper used by every founder-owned RLS policy (rls.sql references it).
-- Defined HERE — after startup_profiles — because as a LANGUAGE sql function its
-- body is validated at CREATE time and references public.startup_profiles.
-- SECURITY DEFINER + the explicit auth.uid() check inside the body means each
-- policy is a single indexed lookup instead of a correlated subquery repeated in
-- 14 policies.
create or replace function private.owns_startup(target_startup_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.startup_profiles sp
    where sp.id = target_startup_id
      and sp.founder_id = (select auth.uid())
  );
$$;

-- Lock the helper down: it must not be callable directly by clients (it is only
-- invoked from inside RLS policies). If a founder query ever errors with
-- "permission denied for function owns_startup", grant execute to authenticated
-- instead — the function's internal auth.uid() check still secures it.
revoke execute on function private.owns_startup(uuid) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 3. Knowledge (global content — read-only to founders, written by service role)
-- -----------------------------------------------------------------------------

-- 3.1 knowledge_cards — the seeded 50-card library (KnowledgeCard contract).
create table public.knowledge_cards (
  id                    uuid primary key default gen_random_uuid(),
  slug                  text not null unique,       -- stable seed key for UPSERT
  title                 text not null,
  card_type             text not null
                          check (card_type in (
                            'stage_definition', 'stage_gate', 'evidence_strength',
                            'interview_rule', 'warning_rule', 'saas_ops', 'action_template'
                          )),
  stage                 text                         -- NULL = global / cross-stage
                          check (stage is null or stage in (
                            'idea_verification', 'customer_problem_fit', 'problem_solution_fit',
                            'product_market_fit', 'transition_to_scale'
                          )),
  principle             text not null,
  diagnostic_rule       text not null,
  evidence_required     text[] not null default '{}',
  anti_pattern          text not null,
  suggested_actions     text[] not null default '{}',
  source_notes          text not null default '',
  confidence            text not null default 'medium'
                          check (confidence in ('low', 'medium', 'high')),
  expert_review_status  text not null default 'unreviewed'
                          check (expert_review_status in (
                            'unreviewed', 'reviewed', 'approved', 'disputed'
                          )),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);

-- Diagnosis (step4) retrieves cards by type (+ optionally stage). This composite
-- index serves `card_type IN (...) [AND stage = ...]` filters.
create index knowledge_cards_card_type_stage_idx
  on public.knowledge_cards (card_type, stage);

comment on table public.knowledge_cards is
  'Global, original-language knowledge library (KnowledgeCard contract). SELECT to authenticated; writes only via service role (seeding/admin).';

-- 3.2 diagnosis_questions — the 11 onboarding questions as config/content.
create table public.diagnosis_questions (
  id           uuid primary key default gen_random_uuid(),
  slug         text not null unique,        -- stable seed key for UPSERT
  position     integer not null unique,     -- display order (1..11)
  prompt       text not null,
  help_text    text,
  answer_type  text not null default 'long_text'
                 check (answer_type in ('short_text', 'long_text')),
  maps_to      text,                        -- structured_context key this answer feeds
  is_active    boolean not null default true,
  created_at   timestamptz not null default now()
);

comment on table public.diagnosis_questions is
  'Global onboarding-question config (the canonical 11 from foundation §0.7). SELECT to authenticated; writes via service role. Seeded alongside the cards.';

-- -----------------------------------------------------------------------------
-- 4. Diagnosis & context (founder-owned)
-- -----------------------------------------------------------------------------

-- 4.1 onboarding_responses — raw + AI-structured answers for one startup.
create table public.onboarding_responses (
  id                  uuid primary key default gen_random_uuid(),
  startup_id          uuid not null references public.startup_profiles (id) on delete cascade,
  raw_answers         jsonb not null default '{}',   -- { question_slug: answer_text }
  structured_context  jsonb not null default '{}',   -- AI-extracted (step3/4)
  status              text not null default 'pending' -- extraction lifecycle (step3/4)
                        check (status in ('pending', 'extracted', 'failed')),
  extraction_model    text,                          -- model that produced structured_context
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

create index onboarding_responses_startup_id_idx on public.onboarding_responses (startup_id);

-- 4.2 assumptions — created BEFORE evidence_items so the FK below resolves.
--     (Assumption contract.) linked_evidence_ids is a UUID[] with no FK to
--     break the assumptions<->evidence circular dependency.
create table public.assumptions (
  id                   uuid primary key default gen_random_uuid(),
  startup_id           uuid not null references public.startup_profiles (id) on delete cascade,
  statement            text not null,
  category             text not null default 'other'
                         check (category in (
                           'customer', 'problem', 'solution', 'channel',
                           'pricing', 'retention', 'other'
                         )),
  risk_level           text not null default 'medium'
                         check (risk_level in ('low', 'medium', 'high')),
  status               text not null default 'untested'
                         check (status in (
                           'untested', 'testing', 'supported', 'weakened', 'invalidated'
                         )),
  linked_evidence_ids  uuid[] not null default '{}',  -- soft refs to evidence_items.id
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);

create index assumptions_startup_id_idx on public.assumptions (startup_id);

-- 4.3 evidence_items — (EvidenceItem contract.) Nullable FK to assumptions.
create table public.evidence_items (
  id                   uuid primary key default gen_random_uuid(),
  startup_id           uuid not null references public.startup_profiles (id) on delete cascade,
  type                 text not null
                         check (type in (
                           'interview_note', 'customer_quote', 'metric', 'campaign_result',
                           'payment_signal', 'prototype_feedback', 'observation'
                         )),
  content              text not null,
  linked_assumption_id uuid references public.assumptions (id) on delete set null,
  strength             smallint not null
                         check (strength between 1 and 9),   -- evidence ladder §0.5
  source               text,
  captured_at          timestamptz not null default now()
);

create index evidence_items_startup_id_idx on public.evidence_items (startup_id);
create index evidence_items_linked_assumption_id_idx
  on public.evidence_items (linked_assumption_id);

-- 4.4 diagnoses — (DiagnosisResult contract.)
create table public.diagnoses (
  id                    uuid primary key default gen_random_uuid(),
  startup_id            uuid not null references public.startup_profiles (id) on delete cascade,
  current_stage         text not null
                          check (current_stage in (
                            'idea_verification', 'customer_problem_fit', 'problem_solution_fit',
                            'product_market_fit', 'transition_to_scale'
                          )),
  confidence            numeric(3,2) not null check (confidence >= 0 and confidence <= 1),
  confidence_rationale  text not null,
  weakest_evidence      text not null,
  riskiest_assumption   text not null,                 -- also written to assumptions
  next_milestone        text not null,
  do_next               text[] not null default '{}',
  do_not_do_yet         text[] not null default '{}',
  stage_scores          jsonb,                         -- optional Record<Stage, 0..1>
  -- provenance / reproducibility (step4 pipeline; NOT part of the DiagnosisResult wire contract)
  model                 text,                          -- model id that produced this diagnosis
  card_ids              uuid[] not null default '{}',  -- knowledge_cards retrieved for this run
  raw_confidence        numeric(3,2)                   -- pre-guardrail confidence
                          check (raw_confidence is null or (raw_confidence >= 0 and raw_confidence <= 1)),
  guardrail_applied     boolean not null default false,-- did a guardrail cap confidence?
  riskiest_assumption_id uuid references public.assumptions (id) on delete set null, -- structured link alongside the text
  created_at            timestamptz not null default now()
);

create index diagnoses_startup_id_idx on public.diagnoses (startup_id);
-- "latest diagnosis for a startup" is a hot dashboard query.
create index diagnoses_startup_created_idx on public.diagnoses (startup_id, created_at desc);

-- -----------------------------------------------------------------------------
-- 5. Action & loop (founder-owned)
-- -----------------------------------------------------------------------------

-- 5.1 action_plans
create table public.action_plans (
  id                     uuid primary key default gen_random_uuid(),
  startup_id             uuid not null references public.startup_profiles (id) on delete cascade,
  stage                  text not null
                           check (stage in (
                             'idea_verification', 'customer_problem_fit', 'problem_solution_fit',
                             'product_market_fit', 'transition_to_scale'
                           )),
  riskiest_assumption_id uuid references public.assumptions (id) on delete set null,
  summary                text not null,
  status                 text not null default 'draft'
                           check (status in ('draft', 'active', 'completed', 'archived')),
  created_at             timestamptz not null default now()
);

create index action_plans_startup_id_idx on public.action_plans (startup_id);

-- 5.2 tasks — (ActionPlanTask contract.) Owns through action_plan_id, but we
--     denormalize startup_id so RLS uses the uniform owns_startup() predicate.
create table public.tasks (
  id                 uuid primary key default gen_random_uuid(),
  action_plan_id     uuid not null references public.action_plans (id) on delete cascade,
  startup_id         uuid not null references public.startup_profiles (id) on delete cascade,
  title              text not null,
  why_it_matters     text not null,
  stage              text not null
                       check (stage in (
                         'idea_verification', 'customer_problem_fit', 'problem_solution_fit',
                         'product_market_fit', 'transition_to_scale'
                       )),
  assumption_tested  text not null,            -- assumption id (as text) or free text
  success_criteria   text not null,
  evidence_to_collect text[] not null default '{}',
  timebox_days       integer not null default 7 check (timebox_days > 0),
  status             text not null default 'todo'
                       check (status in ('todo', 'in_progress', 'done', 'skipped')),
  created_at         timestamptz not null default now()
);

create index tasks_action_plan_id_idx on public.tasks (action_plan_id);
create index tasks_startup_id_idx on public.tasks (startup_id);

-- 5.3 loop_cycles — one diagnose -> review cycle.
create table public.loop_cycles (
  id              uuid primary key default gen_random_uuid(),
  startup_id      uuid not null references public.startup_profiles (id) on delete cascade,
  diagnosis_id    uuid references public.diagnoses (id) on delete set null,
  action_plan_id  uuid references public.action_plans (id) on delete set null,
  status          text not null default 'active'
                    check (status in ('active', 'closed')),
  opened_at       timestamptz not null default now(),
  closed_at       timestamptz
);

create index loop_cycles_startup_id_idx on public.loop_cycles (startup_id);

-- 5.4 weekly_reviews — (WeeklyReview contract.)
create table public.weekly_reviews (
  id                       uuid primary key default gen_random_uuid(),
  startup_id               uuid not null references public.startup_profiles (id) on delete cascade,
  loop_cycle_id            uuid references public.loop_cycles (id) on delete set null, -- the cycle this review closes
  week_of                  date not null,              -- ISO date of the week start
  what_i_did               text not null,
  evidence_collected       text not null,
  what_surprised_me        text not null,
  assumption_strengthened  text,
  assumption_weakened      text,
  decision                 text,                       -- promoted into decisions
  next_focus               text not null,
  created_at               timestamptz not null default now(),
  unique (startup_id, week_of)                          -- one review per week per startup
);

create index weekly_reviews_startup_id_idx on public.weekly_reviews (startup_id);

-- 5.5 decisions — (Decision contract.) Added per review.
create table public.decisions (
  id                     uuid primary key default gen_random_uuid(),
  startup_id             uuid not null references public.startup_profiles (id) on delete cascade,
  loop_cycle_id          uuid references public.loop_cycles (id) on delete set null, -- cycle this decision came from
  decision               text not null,
  context                text not null,
  rationale              text not null,
  based_on_evidence_ids  uuid[] not null default '{}',  -- soft refs to evidence_items.id
  decision_type          text not null
                           check (decision_type in (
                             'pivot', 'persevere', 'narrow', 'pause', 'scale', 'research'
                           )),
  revisit_date           date,
  created_at             timestamptz not null default now()
);

create index decisions_startup_id_idx on public.decisions (startup_id);

-- -----------------------------------------------------------------------------
-- 6. Operating registry (SaaS plugin — founder-owned)
-- -----------------------------------------------------------------------------

-- 6.1 accounts — vendor/account registry.
create table public.accounts (
  id            uuid primary key default gen_random_uuid(),
  startup_id    uuid not null references public.startup_profiles (id) on delete cascade,
  vendor        text not null,
  category      text,                          -- e.g. hosting, email, analytics, payments
  owner         text,
  admin_url     text,
  login_method  text,                          -- e.g. google_sso, email_password
  mfa_enabled   boolean not null default false,
  renewal_date  date,
  monthly_cost  numeric(12,2),
  plan          text,
  criticality   text default 'medium'
                  check (criticality in ('low', 'medium', 'high')),
  notes         text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create index accounts_startup_id_idx on public.accounts (startup_id);

-- 6.2 subscriptions — billing records, optionally tied to an account.
create table public.subscriptions (
  id              uuid primary key default gen_random_uuid(),
  startup_id      uuid not null references public.startup_profiles (id) on delete cascade,
  account_id      uuid references public.accounts (id) on delete set null,
  plan            text,
  billing_cadence text default 'monthly'
                    check (billing_cadence in ('monthly', 'annual', 'quarterly', 'one_time')),
  amount          numeric(12,2),
  renewal_date    date,
  payment_method  text,
  status          text not null default 'active'
                    check (status in ('active', 'trialing', 'past_due', 'canceled')),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create index subscriptions_startup_id_idx on public.subscriptions (startup_id);
create index subscriptions_account_id_idx on public.subscriptions (account_id);

-- -----------------------------------------------------------------------------
-- 7. Memory & timeline (founder-owned)
-- -----------------------------------------------------------------------------

-- 7.1 memory_items — durable extracted facts about the startup.
create table public.memory_items (
  id          uuid primary key default gen_random_uuid(),
  startup_id  uuid not null references public.startup_profiles (id) on delete cascade,
  fact        text not null,
  fact_type   text not null
                check (fact_type in ('profile', 'preference', 'constraint', 'learning')),
  source      text not null
                check (source in ('onboarding', 'evidence', 'review', 'research')),
  confidence  text not null default 'medium'
                check (confidence in ('low', 'medium', 'high')),
  archived    boolean not null default false,
  created_at  timestamptz not null default now()
);

create index memory_items_startup_id_idx on public.memory_items (startup_id);
-- Active-facts lookup excludes archived rows; a partial index keeps it lean.
create index memory_items_active_idx
  on public.memory_items (startup_id) where archived = false;

-- 7.2 timeline_events — append-only activity log.
create table public.timeline_events (
  id          uuid primary key default gen_random_uuid(),
  startup_id  uuid not null references public.startup_profiles (id) on delete cascade,
  event_type  text not null,                  -- e.g. diagnosis_created, evidence_added
  payload     jsonb not null default '{}',
  created_at  timestamptz not null default now()
);

create index timeline_events_startup_id_idx on public.timeline_events (startup_id);
create index timeline_events_startup_created_idx
  on public.timeline_events (startup_id, created_at desc);

-- -----------------------------------------------------------------------------
-- 8. Research (deferrable — step8) (founder-owned)
-- -----------------------------------------------------------------------------

-- 8.1 research_reports — (ResearchReport contract.)
create table public.research_reports (
  id                       uuid primary key default gen_random_uuid(),
  startup_id               uuid not null references public.startup_profiles (id) on delete cascade,
  research_type            text not null
                             check (research_type in (
                               'market_map', 'customer_segment', 'competitor',
                               'pricing', 'channel', 'technical_feasibility'
                             )),
  research_question        text not null,
  key_findings             text[] not null default '{}',
  sources                  text[] not null default '{}',
  confidence               text not null default 'medium'
                             check (confidence in ('low', 'medium', 'high')),
  contradictions_unknowns  text[] not null default '{}',
  implications             text[] not null default '{}',
  recommended_next_action  text not null,
  proposed_memory_updates  text[] not null default '{}',
  -- lifecycle / provenance (step8; NOT part of the ResearchReport wire contract)
  report_mode              text not null default 'knowledge_only'
                             check (report_mode in ('knowledge_only', 'web_search')),
  model                    text,
  status                   text not null default 'draft'
                             check (status in ('draft', 'applied', 'archived')),
  created_at               timestamptz not null default now()
);

create index research_reports_startup_id_idx on public.research_reports (startup_id);

-- -----------------------------------------------------------------------------
-- 9. updated_at maintenance (optional but recommended)
-- -----------------------------------------------------------------------------
-- Generic trigger to keep updated_at fresh on UPDATE. Applied to the mutable
-- tables that carry an updated_at column.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger trg_startup_profiles_updated_at
  before update on public.startup_profiles
  for each row execute function public.set_updated_at();

create trigger trg_knowledge_cards_updated_at
  before update on public.knowledge_cards
  for each row execute function public.set_updated_at();

create trigger trg_assumptions_updated_at
  before update on public.assumptions
  for each row execute function public.set_updated_at();

create trigger trg_accounts_updated_at
  before update on public.accounts
  for each row execute function public.set_updated_at();

create trigger trg_subscriptions_updated_at
  before update on public.subscriptions
  for each row execute function public.set_updated_at();

create trigger trg_onboarding_responses_updated_at
  before update on public.onboarding_responses
  for each row execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- 10. Signup trigger: create a founders row when an auth user is created.
-- -----------------------------------------------------------------------------
-- Lives in a migration alongside the schema. SECURITY DEFINER so it can insert
-- into public.founders from the auth schema's trigger context.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.founders (id, email, display_name)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data ->> 'display_name', new.raw_user_meta_data ->> 'name')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- =============================================================================
-- End schema.sql. Apply rls.sql next, then seed (step2).
-- =============================================================================
