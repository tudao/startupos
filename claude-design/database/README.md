# Database design (reference copy)

These files are **reference copies** so the prototype's mock data (`design-guide/mockups/data.js`) can be
built to match the real database exactly. They are not the source of truth — **do not edit them here.**

| File | What it is | Source of truth |
|---|---|---|
| `schema.sql` | Full Postgres DDL — 18 tables, columns, types, enums (TEXT+CHECK), indexes, triggers | [`../../steps/step1/schema.sql`](../../steps/step1/schema.sql) |
| `rls.sql` | Row-Level Security policies (per-table, per-command) | [`../../steps/step1/rls.sql`](../../steps/step1/rls.sql) |
| `contracts.json` | The wire/TS data contracts + canonical enum value sets | [`../../steps/step0-foundation/contracts.json`](../../steps/step0-foundation/contracts.json) |

If the schema changes, edit it at the source under `/steps`, then re-copy here.

**Use:** `data.js` must use the exact table/column names (snake_case) and enum values from `schema.sql`
and `contracts.json`, so the mock data is a drop-in fixture for `supabase/seed.sql` and the prototype's
components map 1:1 to real Supabase rows.
