# Transaksi dan Migrasi — ACID, Isolation Level, Deadlock, Migrasi Berversi

## 1. ACID

- **Atomicity** — semua atau tidak sama sekali; crash/kegagalan constraint di antara dua `UPDATE` me-rollback seluruh transaksi.
- **Consistency** — constraint berlaku sebelum dan sesudah (DB, bukan hanya aplikasi, yang menegakkannya).
- **Isolation** — transaksi bersamaan berperilaku (sampai tingkat yang bisa dikonfigurasi) seolah serial; lihat §2.
- **Durability** — sekali commit, selamat dari crash (WAL / redo log).

## 2. Isolation level

| Level | Dirty read | Non-repeatable read | Phantom read | Write skew | Default |
|---|---|---|---|---|---|
| `READ UNCOMMITTED` | Mungkin | Mungkin | Mungkin | Mungkin | (Hampir tidak pernah dipakai; PG memperlakukannya sebagai READ COMMITTED) |
| `READ COMMITTED` | Tidak | Mungkin | Mungkin | Mungkin | **PostgreSQL**, Oracle, SQL Server — snapshot per statement |
| `REPEATABLE READ` | Tidak | Tidak | Mungkin (standar); **dicegah di InnoDB** via next-key locking | Mungkin | **MySQL / InnoDB** — snapshot dari awal transaksi |
| `SERIALIZABLE` | Tidak | Tidak | Tidak | Tidak | Opt-in; PG memakai SSI (abort dengan `40001`, retry), MySQL mengubah SELECT polos menjadi locking read (lebih banyak blocking) |

- **Lost update** (read-modify-write di kode aplikasi) mungkin terjadi di READ COMMITTED dan REPEATABLE READ — perbaiki dengan atomic `UPDATE … SET count = count + 1`, `SELECT … FOR UPDATE`, atau kolom `version` optimistis (check-and-retry). Hanya SERIALIZABLE (atau mematerialisasi invariant sebagai baris yang diperebutkan) yang menghentikan **write skew**.
- Cek level saat ini: PG `SHOW transaction_isolation;` — MySQL `SELECT @@transaction_isolation;`

## 3. Deadlock

- A menunggu lock B pada baris 2 sementara B menunggu lock A pada baris 1 → engine mendeteksi siklus dan me-rollback satu korban (`deadlock detected` 40P01 / MySQL 1213 / SQL Server 1205). **Respons yang benar: retry seluruh transaksi dengan backoff** — jangan pernah `WITH (NOLOCK)` lalu berharap.
- Pencegahan: selalu ambil lock dalam **urutan yang sama** di semua transaksi; jaga transaksi tetap pendek; jangan pernah melakukan network call di dalam transaksi; pakai `SELECT … FOR UPDATE SKIP LOCKED` untuk workload bergaya antrean.

Sumber: https://www.ryuslog.com/blog/sql-transactions-acid-isolation-levels-deadlocks · https://sqlint.com/articles/transactions-and-acid-properties-explained · https://codexskills.dev/skills/databases/database-transactions/ · https://www.aicancode.org/how/backend/how-sql-transactions-work

## 4. Migrasi — berversi, jangan pernah DDL manual di produksi

**Prinsip:** setiap perubahan skema adalah file berversi di git, diterapkan berurutan, dicatat di history table (`flyway_schema_history`, `alembic_version`, `django_migrations`, `schema_migrations`); deploy hanya menerapkan yang belum jalan. **Jangan pernah edit migrasi yang sudah teraplikasi** (Flyway memvalidasi checksum-nya); perbaiki ke depan dengan migrasi baru. Utamakan perubahan backward-compatible (tambah kolom nullable → backfill → tambah NOT NULL/constraint) supaya kode lama + baru bisa jalan selama deploy. Catatan: DDL PG transaksional — migrasi yang gagal di-rollback; DDL MySQL implicit commit — migrasi MySQL yang gagal bisa meninggalkan skema setengah teraplikasi (atomic DDL MySQL 8.4 membuat *satu* statement all-or-nothing, tapi bukan migrasi multi-statement).

| Tool | Gaya | Paling cocok untuk |
|---|---|---|
| **Flyway** | SQL-first, berversi `V1__create_users.sql`, `V2__…`; repeatable migration; validasi checksum | Tim cross-language / polyglot; model mental paling sederhana. Kini v13 di bawah Redgate |
| **Liquibase** | Changeset XML/YAML/JSON/SQL, dukungan rollback, governance/validasi | Tim teregulasi, changelog terstruktur. Community 5.x open source; tier komersial kini "Liquibase Secure" |
| **Prisma Migrate** | Schema-driven (`schema.prisma` → migrasi SQL); `prisma migrate dev --create-only` untuk edit SQL manual (partial index / exclusion constraint) | Proyek Prisma / TypeScript |
| **Laravel Migrations** | PHP schema builder; `php artisan make:migration …`, `migrate`, `migrate:status`, `migrate:rollback` | Laravel / PHP |
| **Alembic** | Python, SQLAlchemy; `alembic revision --autogenerate`, `upgrade head` / downgrade | Python / SQLAlchemy |
| **Django / Rails** | Migrasi yang dibuat dari model, reversible bila didukung | Framework-nya masing-masing |
| **Atlas / Sqitch / golang-migrate / dbmate / goose** | Declarative schema-as-code (Atlas) / dependency-aware plan (Sqitch) / CLI ringan (golang-migrate, dbmate, goose) | Schema-as-code + CI diffing; service Go |

Template awal Flyway-style V1 ada di `templates/migration-v1__init.sql`.

Sumber: https://www.cloudspress.com/15-open-source-database-schema-migration-tools-to-consider-in-2024/ · https://www.bytebase.com/blog/top-database-schema-change-tool-evolution/ (2026: Flyway 13, Liquibase 5.1, kategori: versioned CLI / declarative / ORM-integrated / governance) · https://tutorialscenter.com/postgresql/orms-and-migrations (Prisma JSONB/array, Eloquent `jsonb`, Django `django.contrib.postgres`; "Every tool is a variation of the same loop: find which versions have run, apply the missing ones in order, record each")
