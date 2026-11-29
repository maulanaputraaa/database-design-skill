-- ============================================================================
-- Example SaaS multi-tenant schema — PostgreSQL 17–19
-- File: examples/saas-multitenant-postgresql.sql
--
-- Tables: tenants, users (tenant_id), projects, tasks.
-- Pattern: every tenant-scoped table carries tenant_id; queries always filter
-- tenant_id first (composite index (tenant_id, ...)); isolation is enforced
-- with Row Level Security (RLS) — a feature that exists ONLY in PostgreSQL.
-- In MySQL there is no RLS: tenant isolation must be enforced in the app
-- (WHERE tenant_id = ? in every query).
-- Note: this example has NOT been run against a live database — test it
-- on PostgreSQL 18/19 before using it in production (see README.md).
-- ============================================================================

CREATE TABLE tenants (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE users (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  tenant_id BIGINT NOT NULL REFERENCES tenants (id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  role TEXT NOT NULL DEFAULT 'member'
    CHECK (role IN ('owner', 'admin', 'member')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

-- Email unique per tenant (not global), and only for live rows.
CREATE UNIQUE INDEX uq_users_tenant_email ON users (tenant_id, email) WHERE deleted_at IS NULL;
CREATE INDEX idx_users_tenant_created ON users (tenant_id, created_at DESC);

CREATE TABLE projects (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  tenant_id BIGINT NOT NULL REFERENCES tenants (id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  status TEXT NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'archived')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_projects_tenant_created ON projects (tenant_id, created_at DESC);

CREATE TABLE tasks (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  -- tenant_id duplicated into tasks so RLS and the composite index can work
  -- without a JOIN to projects. Keep it consistent in the app (or a trigger):
  -- tasks.tenant_id must always equal projects.tenant_id.
  tenant_id BIGINT NOT NULL REFERENCES tenants (id) ON DELETE CASCADE,
  project_id BIGINT NOT NULL REFERENCES projects (id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  status TEXT NOT NULL DEFAULT 'todo'
    CHECK (status IN ('todo', 'doing', 'done')),
  due_date DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

-- Composite index: tenant_id (equality) first, status, then created_at (sort).
CREATE INDEX idx_tasks_tenant_status ON tasks (tenant_id, status, created_at DESC);
CREATE INDEX idx_tasks_project ON tasks (project_id, created_at DESC);

-- ============================================================================
-- Row Level Security (RLS) — PostgreSQL only
-- ============================================================================
-- How to use: the app MUST run this at the start of every session/connection,
-- before any query:
--   SET app.tenant_id = '42';
-- If app.tenant_id is not set, current_setting() throws an error and the
-- query fails — that is intentional (fail closed, not leaking across tenants).
-- Note: the table owner bypasses RLS by default; use
-- FORCE ROW LEVEL SECURITY if the owner must also obey the policy.

ALTER TABLE tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE tasks ENABLE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation ON tenants
  USING (id = current_setting('app.tenant_id')::bigint);

CREATE POLICY tenant_isolation ON users
  USING (tenant_id = current_setting('app.tenant_id')::bigint);

CREATE POLICY tenant_isolation ON projects
  USING (tenant_id = current_setting('app.tenant_id')::bigint);

CREATE POLICY tenant_isolation ON tasks
  USING (tenant_id = current_setting('app.tenant_id')::bigint);

-- ============================================================================
-- Example queries (with SET app.tenant_id first):
-- ============================================================================

-- List active tasks of one tenant, newest first (using idx_tasks_tenant_status):
-- SET app.tenant_id = '42';
-- SELECT id, title, status, due_date FROM tasks
--   WHERE status <> 'done' AND deleted_at IS NULL
--   ORDER BY created_at DESC LIMIT 20;

-- Count tasks per status within one project:
-- SELECT status, count(*) FROM tasks
--   WHERE project_id = 7 AND deleted_at IS NULL
--   GROUP BY status;
