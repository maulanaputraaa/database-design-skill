-- ============================================================================
-- Contoh skema SaaS multi-tenant — PostgreSQL 17–19
-- File: examples/saas-multitenant-postgresql.sql
--
-- Tabel: tenants, users (tenant_id), projects, tasks.
-- Pola: setiap tabel tenant-scoped membawa tenant_id; query selalu memfilter
-- tenant_id dulu (composite index (tenant_id, ...)); isolasi ditegakkan
-- dengan Row Level Security (RLS) — fitur yang HANYA ada di PostgreSQL.
-- Di MySQL tidak ada RLS: isolasi tenant harus ditegakkan di aplikasi
-- (WHERE tenant_id = ? di setiap query).
-- Perhatian: contoh ini BELUM dijalankan di database live — uji dulu di
-- PostgreSQL 18/19 sebelum dipakai produksi (lihat README.md).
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

-- Email unik per tenant (bukan global), dan hanya untuk baris yang hidup.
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
  -- tenant_id diduplikasi ke tasks supaya RLS dan index komposit bisa jalan
  -- tanpa JOIN ke projects. Jaga konsistensinya di aplikasi (atau trigger):
  -- tasks.tenant_id harus selalu sama dengan projects.tenant_id.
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

-- Composite index: tenant_id (equality) dulu, status, lalu created_at (sort).
CREATE INDEX idx_tasks_tenant_status ON tasks (tenant_id, status, created_at DESC);
CREATE INDEX idx_tasks_project ON tasks (project_id, created_at DESC);

-- ============================================================================
-- Row Level Security (RLS) — hanya PostgreSQL
-- ============================================================================
-- Cara pakai: aplikasi WAJIB menjalankan ini di awal setiap sesi/koneksi,
-- sebelum query apa pun:
--   SET app.tenant_id = '42';
-- Bila app.tenant_id tidak di-set, current_setting() melempar error dan
-- query gagal — itu sengaja (fail closed, bukan bocor antar tenant).
-- Catatan: pemilik tabel (table owner) melewati RLS secara default; pakai
-- FORCE ROW LEVEL SECURITY bila owner juga harus tunduk pada policy.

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
-- Contoh query (dengan SET app.tenant_id lebih dulu):
-- ============================================================================

-- Daftar task aktif satu tenant, terbaru dulu (memakai idx_tasks_tenant_status):
-- SET app.tenant_id = '42';
-- SELECT id, title, status, due_date FROM tasks
--   WHERE status <> 'done' AND deleted_at IS NULL
--   ORDER BY created_at DESC LIMIT 20;

-- Hitung task per status dalam satu project:
-- SELECT status, count(*) FROM tasks
--   WHERE project_id = 7 AND deleted_at IS NULL
--   GROUP BY status;
