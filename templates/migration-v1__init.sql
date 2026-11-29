-- ============================================================================
-- V1__init.sql — Template migrasi Flyway-style V1 (PostgreSQL 17–19)
-- File: templates/migration-v1__init.sql
--
-- Cara pakai (Flyway):
--   1. Simpan file ini sebagai V1__init.sql di folder migrasi (mis. db/migration/).
--   2. Jalankan: flyway migrate
--   3. Flyway mencatatnya di tabel flyway_schema_history. Jangan pernah edit
--      file ini setelah teraplikasi — perbaiki ke depan dengan V2__..., dst.
--
-- Aturan migrasi (lihat references/transactions.md):
--   * DDL PostgreSQL transaksional: migrasi yang gagal di-rollback.
--   * Perubahan backward-compatible dulu: tambah kolom nullable -> backfill
--     -> tambah NOT NULL/constraint, supaya kode lama + baru bisa jalan
--     selama deploy.
--   * Satu migrasi = satu perubahan yang jelas; beri nama deskriptif
--     (V2__add_orders_table.sql, V3__add_email_index.sql, ...).
--
-- Varian framework (bukan file ini — hanya catatan):
--   * Prisma Migrate: definisikan model di schema.prisma, lalu
--     `prisma migrate dev --create-only` untuk mengedit SQL hasil generate
--     (mis. partial index / exclusion constraint).
--   * Laravel: `php artisan make:migration create_users_table`, tulis skema
--     di PHP schema builder, lalu `php artisan migrate`.
-- Perhatian: template ini BELUM dijalankan di database live — uji dulu di
-- PostgreSQL 18/19 sebelum dipakai produksi (lihat README.md).
-- ============================================================================

CREATE TABLE users (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  -- ID publik (UUIDv7) diisi aplikasi; jangan pakai id internal di URL/API.
  public_id UUID NOT NULL UNIQUE,
  email TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

-- Partial unique index: email unik hanya di antara baris yang belum
-- di-soft-delete, supaya email baris terhapus bisa dipakai lagi.
CREATE UNIQUE INDEX uq_users_email_live ON users (lower(email)) WHERE deleted_at IS NULL;
