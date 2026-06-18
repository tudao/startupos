# Step 1 — Database schema + Auth + RLS

> Conforms to `steps/step0-foundation/foundation.md` (§0.2 stack, §0.4 schema, §0.6 contracts)
> and `contracts.json`. Artifacts in this folder: **`schema.sql`** (DDL), **`rls.sql`** (policies),
> this **`plan.md`**. Any deviation from the foundation is flagged in §11.

---

## 1. Objective & scope

**Objective.** Stand up the complete persistence layer so the first founder loop can be stored:
the canonical 18-table schema from foundation §0.4, Supabase Auth wired to a `founders` profile,
and Row-Level Security on every founder-owned table. After this step the database is reproducible
from migrations and safe for a multi-tenant client using the anon key.

**In scope**
- All 18 tables with Postgres types, PK/FK, defaults, constraints, and indexes (`schema.sql`).
- Enum strategy decision (TEXT + CHECK) applied uniformly.
- Auth: `auth.users` → `public.founders` 1:1 via a `handle_new_user` trigger.
- RLS enabled + per-command policies for every table (`rls.sql`), including the global-vs-owned split.
- A SECURITY DEFINER ownership helper `private.owns_startup(uuid)`.
- Migration/sequencing plan (Supabase CLI), seed-vs-schema separation, ER overview.
- The seam that step2 depends on: a stable UNIQUE `slug` on `knowledge_cards` for idempotent UPSERT.

**Explicitly NOT in scope**
- Seed *content* — the 50 knowledge cards (step2) and the 11 `diagnosis_questions` rows are loaded by
  a separate seed file, not by `schema.sql`. (Who authors the 11 questions is flagged in §11.)
- Any application code, API routes, UI, or AI prompts (steps 3–8).
- `pgvector` / embeddings — deferred per foundation §0.3 until the card library reaches the hundreds.
- Realtime, storage buckets, edge functions.

---

## 2. Dependencies & unblocks

**Requires first**
- `step0-foundation` (locked decisions, schema shape, contracts). Read it before this.
- A Supabase project (local stack via `supabase start`, plus a hosted project for deploy).
- Env vars from foundation §0.8 (`NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`,
  `SUPABASE_SERVICE_ROLE_KEY`).

**Unblocks**
- **step2** — needs the `knowledge_cards` table (+ its `slug` UPSERT key) and `diagnosis_questions`.
- **step3** — needs `startup_profiles` and `onboarding_responses`.
- **step4** — needs `knowledge_cards`, `onboarding_responses`, `diagnoses`, `assumptions`, `timeline_events`.
- **steps 5–8** — every read/write path depends on these tables + RLS being in place.

---

## 3. Database design

This is the heart of the step. Full DDL is in **`schema.sql`**; full policies in **`rls.sql`**.
Below is the rationale and the table-by-table reference.

### 3.1 Locked design decisions (cross-cutting)

| Decision | Choice | Why |
|---|---|---|
| **Enums** | `TEXT` columns + `CHECK (col in (...))` | Native PG enums can't `DROP`/`RENAME` values and `ALTER TYPE ADD VALUE` has transaction caveats. This MVP's vocabularies still move; CHECK lists alter in a one-line migration. The *value sets* are still fixed by `contracts.json`. |
| **String arrays** | `text[]` (default `'{}'`) | `evidence_required`, `suggested_actions`, `do_next`, `key_findings`, etc. are ordered string lists; `text[]` is native, indexable, and maps cleanly to TS `string[]` via supabase-js. |
| **ID arrays** | `uuid[]`, **no FK**, default `'{}'` | `assumptions.linked_evidence_ids`, `decisions.based_on_evidence_ids` are soft references. Postgres cannot FK-constrain array elements; integrity is enforced in app/zod. This breaks the assumptions↔evidence circular dependency. |
| **`tasks` ownership** | denormalized `startup_id` **and** `action_plan_id` | `tasks` owns through its plan, which would force a nested subquery in RLS. A denormalized, indexed `startup_id` lets every owned table share ONE predicate. |
| **PKs** | `uuid` `default gen_random_uuid()` (from `pgcrypto`) | Opaque, client-generatable, no enumeration; foundation contracts type ids as `string`. Exception: `founders.id` = `auth.users.id` (no default). |
| **Seed idempotency** | UNIQUE `slug` on `knowledge_cards` + `diagnosis_questions` | DB-generated uuid with no natural key would duplicate on re-seed. `slug` lets step2 `INSERT ... ON CONFLICT (slug) DO UPDATE`. |
| **Timestamps** | `timestamptz`, `default now()`; date-only fields `date` | TZ-aware everywhere except week/renewal/revisit which are calendar dates. |

### 3.2 Table inventory (18 tables)

**Identity & ownership**
- `founders` — PK `id uuid` = `auth.users(id)` `ON DELETE CASCADE`; `email`, `display_name`, `created_at`.
- `startup_profiles` — PK uuid; FK `founder_id → founders(id)` cascade; `name`, `one_liner`,
  `business_model` (default `'saas'`), `icp`, `problem`, `current_stage` (CHECK = 5 stages, nullable),
  `created_at`, `updated_at`. Index: `founder_id`. **Tenant root for RLS.**

**Global content (read-only to founders, writes via service role)**
- `knowledge_cards` — KnowledgeCard contract. PK uuid; UNIQUE `slug`; `title`, `card_type` (CHECK = 7
  types), `stage` (CHECK = 5 stages or NULL), `principle`, `diagnostic_rule`, `evidence_required text[]`,
  `anti_pattern`, `suggested_actions text[]`, `source_notes`, `confidence` (CHECK low/med/high),
  `expert_review_status` (CHECK unreviewed/reviewed/approved/disputed), timestamps. Index:
  `(card_type, stage)` — the step4 retrieval filter.
- `diagnosis_questions` — PK uuid; UNIQUE `slug`; UNIQUE `position` (1..11); `prompt`, `help_text`,
  `answer_type` (CHECK short/long_text), `maps_to`, `is_active`, `created_at`.

**Diagnosis & context (owned)**
- `onboarding_responses` — FK `startup_id`; `raw_answers jsonb`, `structured_context jsonb`, `created_at`.
- `assumptions` *(created before evidence_items)* — Assumption contract. FK `startup_id`; `statement`,
  `category` (CHECK 7), `risk_level` (CHECK 3), `status` (CHECK 5), `linked_evidence_ids uuid[]`, timestamps.
- `evidence_items` — EvidenceItem contract. FK `startup_id`; `type` (CHECK 7); `content`;
  `linked_assumption_id` nullable FK → `assumptions(id)` `ON DELETE SET NULL`; `strength smallint`
  CHECK 1..9; `source`; `captured_at`. Index: `startup_id`, `linked_assumption_id`.
- `diagnoses` — DiagnosisResult contract. FK `startup_id`; `current_stage` (CHECK 5);
  `confidence numeric(3,2)` CHECK 0..1; `confidence_rationale`, `weakest_evidence`, `riskiest_assumption`,
  `next_milestone`, `do_next text[]`, `do_not_do_yet text[]`, `stage_scores jsonb`, `created_at`.
  Index: `(startup_id, created_at desc)` — "latest diagnosis" is a hot dashboard read.

**Action & loop (owned)**
- `action_plans` — FK `startup_id`; `stage` (CHECK 5); `riskiest_assumption_id` nullable FK; `summary`;
  `status` (CHECK draft/active/completed/archived); `created_at`.
- `tasks` — ActionPlanTask contract. FK `action_plan_id` (cascade) + denormalized FK `startup_id`;
  `title`, `why_it_matters`, `stage` (CHECK 5), `assumption_tested`, `success_criteria`,
  `evidence_to_collect text[]`, `timebox_days int` (>0), `status` (CHECK 4). Index: both FKs.
- `loop_cycles` — FK `startup_id`; nullable FKs `diagnosis_id`, `action_plan_id`; `status` (active/closed);
  `opened_at`, `closed_at`.
- `weekly_reviews` — WeeklyReview contract. FK `startup_id`; `week_of date`; the six text fields;
  `decision` (nullable, promoted into `decisions`); UNIQUE `(startup_id, week_of)`.
- `decisions` — Decision contract. FK `startup_id`; `decision`, `context`, `rationale`,
  `based_on_evidence_ids uuid[]`, `decision_type` (CHECK 6), `revisit_date date`, `created_at`.

**Operating registry (owned)**
- `accounts` — FK `startup_id`; `vendor`, `category`, `owner`, `admin_url`, `login_method`,
  `mfa_enabled bool`, `renewal_date date`, `monthly_cost numeric(12,2)`, `plan`, `criticality`
  (CHECK 3), `notes`, timestamps.
- `subscriptions` — FK `startup_id`; nullable FK `account_id → accounts(id)` `ON DELETE SET NULL`;
  `plan`, `billing_cadence` (CHECK 4), `amount numeric(12,2)`, `renewal_date`, `payment_method`,
  `status` (CHECK active/trialing/past_due/canceled). Index: `startup_id`, `account_id`.

**Memory & timeline (owned)**
- `memory_items` — FK `startup_id`; `fact`; `fact_type` (CHECK profile/preference/constraint/learning);
  `source` (CHECK onboarding/evidence/review/research); `confidence` (CHECK 3); `archived bool`.
  Partial index `(startup_id) WHERE archived = false`.
- `timeline_events` — append-only. FK `startup_id`; `event_type`; `payload jsonb`; `created_at`.
  Index: `(startup_id, created_at desc)`.

**Research (deferrable — step8) (owned)**
- `research_reports` — ResearchReport contract. FK `startup_id`; `research_type` (CHECK 6),
  `research_question`, `key_findings text[]`, `sources text[]`, `confidence` (CHECK 3),
  `contradictions_unknowns text[]`, `implications text[]`, `recommended_next_action`,
  `proposed_memory_updates text[]`, `created_at`.

### 3.3 RLS design

- **Helper:** `private.owns_startup(target_startup_id uuid) RETURNS boolean` — `SECURITY DEFINER`,
  `STABLE`, `search_path = ''`, body checks `startup_profiles.founder_id = (select auth.uid())`.
  `EXECUTE` revoked from `public, anon, authenticated` (callable only inside policies). Lives in the
  non-exposed `private` schema. One helper, used by 14 owned-table policies.
- **Identity tables** use a direct comparison (`id`/`founder_id = (select auth.uid())`), NOT the helper
  (the helper itself queries `startup_profiles`, so it can't gate `startup_profiles`).
- **Owned tables**: separate `select`/`insert`/`update`/`delete` policies, `TO authenticated`,
  `USING (private.owns_startup(startup_id))` and `WITH CHECK (...)` on writes.
- **`timeline_events`**: select + insert only (append-only log; immutable to clients).
- **Global tables** (`knowledge_cards`, `diagnosis_questions`): `SELECT ... USING (true) TO authenticated`
  and **no write policy**. The `service_role` key **bypasses RLS**, so a "service role can write"
  policy would be dead code; the absence of a write policy is the correct lockout for clients.
- **Performance**: `auth.uid()` is wrapped as `(select auth.uid())` so it is evaluated once per
  statement; every column used in a policy (`founder_id`, `startup_id`, FKs) is indexed.

### 3.4 ER overview (relationships)

```mermaid
erDiagram
  auth_users ||--|| founders : "id (1:1)"
  founders ||--o{ startup_profiles : "founder_id"

  startup_profiles ||--o{ onboarding_responses : startup_id
  startup_profiles ||--o{ assumptions : startup_id
  startup_profiles ||--o{ evidence_items : startup_id
  startup_profiles ||--o{ diagnoses : startup_id
  startup_profiles ||--o{ action_plans : startup_id
  startup_profiles ||--o{ tasks : startup_id
  startup_profiles ||--o{ loop_cycles : startup_id
  startup_profiles ||--o{ weekly_reviews : startup_id
  startup_profiles ||--o{ decisions : startup_id
  startup_profiles ||--o{ accounts : startup_id
  startup_profiles ||--o{ subscriptions : startup_id
  startup_profiles ||--o{ memory_items : startup_id
  startup_profiles ||--o{ timeline_events : startup_id
  startup_profiles ||--o{ research_reports : startup_id

  assumptions ||--o{ evidence_items : "linked_assumption_id (nullable)"
  assumptions ||--o{ action_plans : "riskiest_assumption_id (nullable)"
  action_plans ||--o{ tasks : action_plan_id
  diagnoses ||--o{ loop_cycles : "diagnosis_id (nullable)"
  action_plans ||--o{ loop_cycles : "action_plan_id (nullable)"
  accounts ||--o{ subscriptions : "account_id (nullable)"

  knowledge_cards }o..o{ diagnoses : "consumed by step4 prompt (no FK)"
  diagnosis_questions }o..o{ onboarding_responses : "answered by (no FK)"
```

*Soft links (no DB FK, enforced in app):* `assumptions.linked_evidence_ids → evidence_items.id`,
`decisions.based_on_evidence_ids → evidence_items.id`, knowledge_cards / diagnosis_questions are
referenced by content (slug/id in jsonb), not by FK.

---

## 4. API / server design

Step 1 ships no application routes — but it fixes the contracts every later route depends on.

- **Two clients.** Browser uses the **anon key** (RLS-protected, only ever sees the founder's own
  rows). Server AI/privileged routes use the **service-role key** (bypasses RLS) and MUST re-derive
  `startup_id` from the authenticated session — never trust a client-supplied `startup_id` without an
  ownership check (`select id from startup_profiles where founder_id = auth.uid()`).
- **Response shape (later steps).** `{ data, error }` per foundation §0.9. All inputs and all LLM
  outputs validated with zod schemas that mirror `contracts.json`.
- **Generated types.** After migration, run `supabase gen types typescript` to emit DB types; the zod
  contract schemas are the source of truth for the *shape*, the generated types catch column drift.
- **CHECK ↔ zod parity.** Each CHECK list (card_type, decision_type, statuses, …) corresponds 1:1 to a
  zod enum. Keep them in sync; a CI assertion comparing the two is recommended in step3+.

---

## 5. UI design

No UI in this step. Two requirements this step imposes on later UI:

1. **Auth gate.** Every founder screen assumes a logged-in `auth.users` row and a matching `founders`
   row (created by the signup trigger). The first post-login screen (step3 onboarding) creates the
   `startup_profiles` row; until it exists, owned-table queries correctly return empty under RLS.
2. **Empty-state correctness.** Because RLS returns zero rows (not an error) before a startup exists,
   list screens must render an empty state rather than treating "no rows" as a failure.

---

## 6. AI / prompt design

Not an AI step. One forward-looking contract is locked here for step4:

- **Card retrieval surface.** Diagnosis (step4) reads cards with
  `card_type IN ('stage_definition','stage_gate','evidence_strength','warning_rule')` — 4 of the 7
  types — and passes them all into the Opus prompt (no vector search at 50 cards, per §0.3). The
  `(card_type, stage)` index on `knowledge_cards` serves exactly this filter. The other three types
  (`interview_rule`, `saas_ops`, `action_template`) feed steps 5/6, not diagnosis.

---

## 7. Acceptance criteria

1. `supabase db reset` applies migrations cleanly from empty → all 18 tables, with no FK/order errors.
2. All 18 tables exist in `public` with the columns, types, defaults, and CHECK constraints in §3.2.
3. `gen_random_uuid()` resolves (pgcrypto present); every owned table PK defaults to a uuid.
4. Inserting a row into `auth.users` (e.g. via `supabase` signup) auto-creates the matching `founders`
   row (`handle_new_user` trigger fires; `founders.id = auth.users.id`).
5. `knowledge_cards.slug` and `diagnosis_questions.slug` are UNIQUE; a re-run of a sample
   `INSERT ... ON CONFLICT (slug) DO UPDATE` does not create duplicates.
6. RLS is ENABLED on all 18 tables (`pg_tables.rowsecurity = true` for each).
7. **Isolation test (the key one):** with two founders A and B each owning a startup, the anon-key
   client for A can read/write only A's rows across every owned table; A sees zero of B's rows and
   any attempt to insert with B's `startup_id` is rejected by `WITH CHECK`.
8. Any authenticated user can `SELECT` from `knowledge_cards` and `diagnosis_questions`; an anon-key
   `INSERT`/`UPDATE`/`DELETE` on those two tables is denied.
9. `private.owns_startup` is not directly executable by `anon`/`authenticated`
   (`has_function_privilege` returns false).
10. The `do_next`/`evidence_required`/`uuid[]` array columns round-trip correctly through supabase-js.

---

## 8. Test plan

**Automated (pgTAP or a SQL test script run in CI against the local stack)**
- Schema introspection: assert each table, key column type, and that `rowsecurity` is true (queries on
  `information_schema.columns`, `pg_constraint`, `pg_tables`).
- CHECK enforcement: parameterized inserts of an out-of-set value for each CHECK column expect failure
  (e.g. `card_type = 'bogus'`, `strength = 0`, `confidence = 1.5`).
- Trigger: insert into `auth.users`, assert a `founders` row appears; assert `updated_at` advances on
  an `UPDATE` to a triggered table.
- RLS isolation: seed founders A and B (set the JWT/`request.jwt.claims` for each via
  `set local role authenticated` + `set local request.jwt.claim.sub`), then assert cross-tenant SELECT
  returns 0 rows and cross-tenant INSERT raises.

**Manual (Supabase Studio + a throwaway script)**
- Run `supabase db reset`; confirm green. Open Studio → Auth → add two users → confirm two `founders`.
- For each user, create a `startup_profiles` row; add an `assumption` + `evidence_item`; confirm via the
  SQL editor (impersonating each user with RLS on) that each sees only their own.
- Confirm the global tables read but don't write from the anon client.

**Definition of done:** acceptance criteria 1–10 pass and the cross-tenant isolation walkthrough is clean.

---

## 9. Risks & edge cases

- **`auth.users` trigger ownership.** Triggers on the `auth` schema require sufficient privilege; in a
  hosted Supabase project `handle_new_user` runs `SECURITY DEFINER` owned by `postgres`. Verify it
  survives `db reset` and that `raw_user_meta_data` may be null (we `coalesce`).
- **Orphaned soft refs.** `linked_evidence_ids`/`based_on_evidence_ids` are not FK-enforced; deleting an
  evidence row leaves dangling uuids. Acceptable for MVP; app code should filter missing ids. Note for a
  future cleanup job.
- **`service_role` over-reach.** Because it bypasses RLS, any server bug that forgets to scope by
  `startup_id` can cross tenants. Mitigation: a single server-side `getOwnedStartupId(session)` helper
  used by all privileged writes; code review checklist item.
- **Enum evolution.** Adding a value = `ALTER TABLE ... DROP CONSTRAINT ... ADD CONSTRAINT ... CHECK(...)`
  in a migration. Cheaper than native enums but must touch every place the list is duplicated (DDL +
  zod). Keep the canonical list in `contracts.json`.
- **`weekly_reviews` uniqueness.** `UNIQUE (startup_id, week_of)` blocks two reviews for the same week;
  intended, but the UI must upsert/edit rather than insert a second.
- **`numeric(3,2)` confidence range.** Holds 0.00–1.00 but also up to 9.99; the CHECK `0..1` is the real
  guard. Keep both.
- **Timezone of `week_of`/`renewal_date`.** Stored as `date` (no TZ); compute "week start" consistently
  in app (e.g. ISO Monday, UTC) to avoid off-by-one.

---

## 10. Effort & sub-task sequencing

Ordered checklist (each is a small migration or verification):

1. [ ] `supabase init`; confirm local stack starts (`supabase start`).
2. [ ] Migration `0001_extensions_and_helpers`: `pgcrypto`, `private` schema, `public.set_updated_at`.
       (From `schema.sql` §0–1, 9.) **Do NOT create `private.owns_startup` here** — as a LANGUAGE sql
       function its body is validated at CREATE time and references `startup_profiles`, which doesn't
       exist yet. It is created in 0002 after the table.
3. [ ] Migration `0002_identity`: `founders`, `startup_profiles` (+ index, updated_at trigger), then
       `private.owns_startup` + its `revoke`. (It only needs to exist before the RLS migration 0010.)
4. [ ] Migration `0003_auth_trigger`: `handle_new_user` + `on_auth_user_created`.
5. [ ] Migration `0004_global_content`: `knowledge_cards` (+ slug, `(card_type,stage)` index),
       `diagnosis_questions`.
6. [ ] Migration `0005_diagnosis_context`: `onboarding_responses`, `assumptions`, `evidence_items`,
       `diagnoses` (order matters: assumptions before evidence_items).
7. [ ] Migration `0006_action_loop`: `action_plans`, `tasks`, `loop_cycles`, `weekly_reviews`, `decisions`.
8. [ ] Migration `0007_registry`: `accounts`, `subscriptions`.
9. [ ] Migration `0008_memory_timeline`: `memory_items`, `timeline_events`.
10. [ ] Migration `0009_research`: `research_reports`.
11. [ ] Migration `0010_rls`: everything in `rls.sql` (enable + policies, all 18 tables).
12. [ ] `supabase db reset` end-to-end; run the pgTAP/SQL test script (acceptance §7).
13. [ ] `supabase gen types typescript` → commit generated types for later steps.
14. [ ] Hand off to step2 (loader UPSERTs on `slug`) and confirm `diagnosis_questions` seed owner (§11).

> **Migration vs single-file note.** `schema.sql` and `rls.sql` in this folder are the *canonical
> consolidated* DDL for review and for a fast `psql -f` bootstrap. For production reproducibility, split
> them into the numbered `supabase/migrations/*.sql` files above (same SQL, chunked). Production state
> must be rebuildable from `supabase/migrations` per foundation §0.9.

**Seed-vs-schema separation.** `schema.sql` creates structure only. Content rows
(50 `knowledge_cards`, 11 `diagnosis_questions`) live in a seed file owned by step2 (`supabase/seed.sql`
or a Node loader), applied after migrations and re-runnable via `ON CONFLICT (slug)`. This keeps schema
migrations deterministic and lets the card library evolve without schema churn.

---

## 11. Open questions / decisions to confirm

1. **Who seeds `diagnosis_questions`?** The canonical 11 questions live in foundation §0.7, but neither
   step1 (schema only) nor step2 (knowledge cards) is *explicitly* tasked with inserting the rows.
   **Proposed:** include them in step2's seed file (it already builds an idempotent slug-based loader)
   OR add a tiny `0004b_seed_questions` here. Flagging so the orchestrator picks one owner. *(Defaulting
   to: step2 seed loader, since the machinery is identical.)*
2. **Enum strategy is a deviation surface, not a schema-shape change.** Foundation §0.6 lists the value
   sets but does not mandate native PG enums vs CHECK. We chose **TEXT + CHECK**. If the orchestrator
   prefers native enums for any reason, only the column type changes — value sets are identical. Confirm.
3. **`tasks.startup_id` denormalization** is an addition not present in the foundation's terse column
   list (which only names `action_plan_id`). It is additive (does not rename anything) and exists solely
   to keep RLS uniform. Confirm acceptable; alternative is a nested-subquery policy.
4. **`updated_at` on `knowledge_cards`/`diagnosis_questions`** and the extra status enums on `accounts`/
   `subscriptions`/`loop_cycles`/`action_plans` (e.g. `status` value lists) are reasonable specifics the
   foundation left open. Confirm the chosen value sets (see `schema.sql`).
5. **Soft uuid[] references** (`linked_evidence_ids`, `based_on_evidence_ids`) intentionally have no FK.
   Confirm we accept app-level integrity for the MVP rather than a junction table.
6. **`pgvector`** stays disabled (per §0.3). Confirm the trigger for re-introducing it (card count ≫ 50)
   is owned by a later step, not retrofitted now.
