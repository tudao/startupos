-- =============================================================================
-- AI Startup Operating Framework — Step 1: Row-Level Security (policies)
-- =============================================================================
-- Apply AFTER schema.sql (it depends on tables + private.owns_startup()).
--
-- Model (foundation §0.4 "RLS principle"):
--   * Founder-owned tables: a row is visible/mutable iff it belongs to a
--     startup the current user owns. The check is private.owns_startup(startup_id)
--     (or, for the two identity tables, a direct auth.uid() comparison).
--   * Global content (knowledge_cards, diagnosis_questions): SELECT to any
--     authenticated user; NO write policy is created. Writes happen via the
--     service-role key, and the `service_role` BYPASSES RLS entirely — so a
--     "service role can insert" policy would be dead code. Absence of a write
--     policy is the correct, intentional lockout for anon/authenticated.
--
-- Conventions (Supabase RLS best practices):
--   * One policy PER command (select / insert / update / delete) for clarity
--     and least privilege — not a single FOR ALL policy.
--   * Scope every policy `TO authenticated` so anon never matches.
--   * Wrap auth.uid() as (select auth.uid()) so the planner caches it once per
--     statement instead of per row.
--   * USING governs which rows are visible (select/update/delete);
--     WITH CHECK governs what new/updated rows are allowed (insert/update).
--   * Every column referenced by a policy is indexed in schema.sql
--     (founder_id, startup_id, and the FK columns).
--
-- Writes from AI/server routes use the service role key and therefore bypass
-- these policies — but the application MUST still scope by the authenticated
-- founder's startup_id (never trust a client-supplied startup_id). RLS is the
-- backstop for the anon/authenticated client paths.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Identity & ownership
-- -----------------------------------------------------------------------------

-- 1.1 founders — a user may read/update only their own profile row.
--     INSERT is done by the handle_new_user trigger (service-definer); we also
--     allow a self-insert as a fallback for id = auth.uid(). No DELETE policy
--     (account deletion cascades from auth.users).
alter table public.founders enable row level security;

create policy founders_select_own
  on public.founders for select to authenticated
  using (id = (select auth.uid()));

create policy founders_insert_self
  on public.founders for insert to authenticated
  with check (id = (select auth.uid()));

create policy founders_update_own
  on public.founders for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- 1.2 startup_profiles — the tenant root. Ownership is the direct founder_id
--     link (do NOT use owns_startup here — that function queries this very table).
alter table public.startup_profiles enable row level security;

create policy startup_profiles_select_own
  on public.startup_profiles for select to authenticated
  using (founder_id = (select auth.uid()));

create policy startup_profiles_insert_own
  on public.startup_profiles for insert to authenticated
  with check (founder_id = (select auth.uid()));

create policy startup_profiles_update_own
  on public.startup_profiles for update to authenticated
  using (founder_id = (select auth.uid()))
  with check (founder_id = (select auth.uid()));

create policy startup_profiles_delete_own
  on public.startup_profiles for delete to authenticated
  using (founder_id = (select auth.uid()));

-- -----------------------------------------------------------------------------
-- 2. Global content (read-only to founders; writes via service role bypass)
-- -----------------------------------------------------------------------------

-- 2.1 knowledge_cards — SELECT only. No insert/update/delete policy on purpose.
alter table public.knowledge_cards enable row level security;

create policy knowledge_cards_select_all
  on public.knowledge_cards for select to authenticated
  using (true);

-- 2.2 diagnosis_questions — SELECT only (active questions are filtered in app).
alter table public.diagnosis_questions enable row level security;

create policy diagnosis_questions_select_all
  on public.diagnosis_questions for select to authenticated
  using (true);

-- -----------------------------------------------------------------------------
-- 3. Founder-owned tables — uniform owns_startup(startup_id) predicate.
--    Pattern repeated per table: select/insert/update/delete, all TO
--    authenticated, USING + WITH CHECK on the same ownership expression.
-- -----------------------------------------------------------------------------

-- Helper note: private.owns_startup(uuid) returns true iff the given startup_id
-- belongs to a startup_profiles row whose founder_id = auth.uid().

-- 3.1 onboarding_responses
alter table public.onboarding_responses enable row level security;
create policy onboarding_responses_select on public.onboarding_responses for select to authenticated
  using (private.owns_startup(startup_id));
create policy onboarding_responses_insert on public.onboarding_responses for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy onboarding_responses_update on public.onboarding_responses for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy onboarding_responses_delete on public.onboarding_responses for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.2 assumptions
alter table public.assumptions enable row level security;
create policy assumptions_select on public.assumptions for select to authenticated
  using (private.owns_startup(startup_id));
create policy assumptions_insert on public.assumptions for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy assumptions_update on public.assumptions for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy assumptions_delete on public.assumptions for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.3 evidence_items
alter table public.evidence_items enable row level security;
create policy evidence_items_select on public.evidence_items for select to authenticated
  using (private.owns_startup(startup_id));
create policy evidence_items_insert on public.evidence_items for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy evidence_items_update on public.evidence_items for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy evidence_items_delete on public.evidence_items for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.4 diagnoses
alter table public.diagnoses enable row level security;
create policy diagnoses_select on public.diagnoses for select to authenticated
  using (private.owns_startup(startup_id));
create policy diagnoses_insert on public.diagnoses for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy diagnoses_update on public.diagnoses for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy diagnoses_delete on public.diagnoses for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.5 action_plans
alter table public.action_plans enable row level security;
create policy action_plans_select on public.action_plans for select to authenticated
  using (private.owns_startup(startup_id));
create policy action_plans_insert on public.action_plans for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy action_plans_update on public.action_plans for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy action_plans_delete on public.action_plans for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.6 tasks — owns through action_plan_id, but the denormalized startup_id lets
--     us reuse the exact same predicate (no nested subquery through action_plans).
alter table public.tasks enable row level security;
create policy tasks_select on public.tasks for select to authenticated
  using (private.owns_startup(startup_id));
create policy tasks_insert on public.tasks for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy tasks_update on public.tasks for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy tasks_delete on public.tasks for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.7 loop_cycles
alter table public.loop_cycles enable row level security;
create policy loop_cycles_select on public.loop_cycles for select to authenticated
  using (private.owns_startup(startup_id));
create policy loop_cycles_insert on public.loop_cycles for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy loop_cycles_update on public.loop_cycles for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy loop_cycles_delete on public.loop_cycles for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.8 weekly_reviews
alter table public.weekly_reviews enable row level security;
create policy weekly_reviews_select on public.weekly_reviews for select to authenticated
  using (private.owns_startup(startup_id));
create policy weekly_reviews_insert on public.weekly_reviews for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy weekly_reviews_update on public.weekly_reviews for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy weekly_reviews_delete on public.weekly_reviews for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.9 decisions
alter table public.decisions enable row level security;
create policy decisions_select on public.decisions for select to authenticated
  using (private.owns_startup(startup_id));
create policy decisions_insert on public.decisions for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy decisions_update on public.decisions for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy decisions_delete on public.decisions for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.10 accounts
alter table public.accounts enable row level security;
create policy accounts_select on public.accounts for select to authenticated
  using (private.owns_startup(startup_id));
create policy accounts_insert on public.accounts for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy accounts_update on public.accounts for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy accounts_delete on public.accounts for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.11 subscriptions
alter table public.subscriptions enable row level security;
create policy subscriptions_select on public.subscriptions for select to authenticated
  using (private.owns_startup(startup_id));
create policy subscriptions_insert on public.subscriptions for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy subscriptions_update on public.subscriptions for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy subscriptions_delete on public.subscriptions for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.12 memory_items
alter table public.memory_items enable row level security;
create policy memory_items_select on public.memory_items for select to authenticated
  using (private.owns_startup(startup_id));
create policy memory_items_insert on public.memory_items for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy memory_items_update on public.memory_items for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy memory_items_delete on public.memory_items for delete to authenticated
  using (private.owns_startup(startup_id));

-- 3.13 timeline_events — append-only by design: select + insert only.
--      No update/delete policy (the log is immutable for clients; service role
--      can still correct entries by bypassing RLS).
alter table public.timeline_events enable row level security;
create policy timeline_events_select on public.timeline_events for select to authenticated
  using (private.owns_startup(startup_id));
create policy timeline_events_insert on public.timeline_events for insert to authenticated
  with check (private.owns_startup(startup_id));

-- 3.14 research_reports
alter table public.research_reports enable row level security;
create policy research_reports_select on public.research_reports for select to authenticated
  using (private.owns_startup(startup_id));
create policy research_reports_insert on public.research_reports for insert to authenticated
  with check (private.owns_startup(startup_id));
create policy research_reports_update on public.research_reports for update to authenticated
  using (private.owns_startup(startup_id)) with check (private.owns_startup(startup_id));
create policy research_reports_delete on public.research_reports for delete to authenticated
  using (private.owns_startup(startup_id));

-- =============================================================================
-- RLS coverage summary (18 tables):
--   Identity:        founders (own), startup_profiles (own via founder_id)
--   Global SELECT:   knowledge_cards, diagnosis_questions
--   Owned (full):    onboarding_responses, assumptions, evidence_items,
--                    diagnoses, action_plans, tasks, loop_cycles,
--                    weekly_reviews, decisions, accounts, subscriptions,
--                    memory_items, research_reports
--   Owned (append):  timeline_events (select + insert only)
-- Every owned table referenced by a policy column has a matching index in
-- schema.sql. Service role bypasses all of the above by design.
-- =============================================================================
