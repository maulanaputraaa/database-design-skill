-- ============================================================================
-- V1__init.sql — Flyway-style V1 migration template (PostgreSQL 17–19)
-- File: templates/migration-v1__init.sql
--
-- How to use (Flyway):
--   1. Save this file as V1__init.sql in the migration folder (e.g. db/migration/).
--   2. Run: flyway migrate
--   3. Flyway records it in the flyway_schema_history table. Never edit
--      this file after it has been applied — fix forward with V2__..., etc.
--
-- Migration rules (see references/transactions.md):
--   * PostgreSQL DDL is transactional: a failed migration is rolled back.
--   * Backward-compatible changes first: add a nullable column -> backfill
--     -> add NOT NULL/constraint, so old + new code can run
--     during the deploy.
--   * One migration = one clear change; give it a descriptive name
--     (V2__add_orders_table.sql, V3__add_email_index.sql, ...).
--
-- Framework variants (not this file — notes only):
--   * Prisma Migrate: define the model in schema.prisma, then
--     `prisma migrate dev --create-only` to edit the generated SQL
--     (e.g. partial index / exclusion constraint).
--   * Laravel: `php artisan make:migration create_users_table`, write the schema
--     in the PHP schema builder, then `php artisan migrate`.
-- Note: this template has NOT been run against a live database — test it
-- on PostgreSQL 18/19 before using it in production (see README.md).
-- ============================================================================

CREATE TABLE users (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  -- Public ID (UUIDv7) filled in by the app; do not use the internal id in URLs/APIs.
  public_id UUID NOT NULL UNIQUE,
  email TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

-- Partial unique index: email unique only among rows not yet
-- soft-deleted, so a deleted row's email can be reused.
CREATE UNIQUE INDEX uq_users_email_live ON users (lower(email)) WHERE deleted_at IS NULL;
