---
name: database-design
description: Merancang database MySQL dan PostgreSQL dari nol: proses perencanaan, ERD, normalisasi 3NF, tipe data, primary key, indexing, relasi, anti-pattern performa, transaksi & migrasi, keamanan & backup. Dipakai saat user meminta desain database baru, review skema, memilih MySQL vs PostgreSQL, atau memperbaiki query lambat.
---

# database-design

## Overview

Skill ini memandu perancangan database relasional dari nol sampai siap migrasi: kumpulkan kebutuhan → petakan entitas dan relasi → gambar ERD → normalisasi 3NF → tulis skema (tipe data, PK, FK, constraint, index) → uji dengan query nyata → kirim lewat migrasi berversi. Berlaku untuk MySQL 8.4 LTS / 9.7 LTS dan PostgreSQL 17–19. MySQL 8.0 sudah end-of-life (Apr 2026); jangan pakai untuk proyek baru.

## When to Use

- User meminta desain database baru (aplikasi, toko online, SaaS, dsb).
- User meminta review atau perbaikan skema yang sudah ada.
- User bingung memilih MySQL vs PostgreSQL.
- User mengeluh query lambat, deadlock, atau migrasi berantakan.
- User meminta contoh skema, ERD, atau template migrasi.

## Workflow — 9 langkah

1. **Kumpulkan kebutuhan bisnis** — wawancara pengguna akhir, petakan workflow harian, tulis apa yang harus disimpan, dilakukan, dan diambil.
2. **Pahami roadmap** — rancang untuk 1–2 langkah berikutnya yang sudah diketahui, bukan semua hipotesis.
3. **Identifikasi entitas & atribut** — kata benda yang butuh disimpan dan punya identitas unik. Tiap entitas wajib punya PK. Tambah kolom audit sejak awal (`created_at`, `updated_at`, `deleted_at` bila soft delete).
4. **Petakan relasi & kardinalitas** — 1:1, 1:N, N:N; tentukan arah FK dan `ON DELETE` secara eksplisit untuk setiap FK.
5. **Gambar ERD logis** — konseptual → logis → fisik. Notasi Crow's Foot. Versikan ERD seperti kode.
6. **Validasi terhadap kebutuhan** — telusuri tiap user story/query lewat model. Kalau tidak bisa dijawab tanpa join yang patologis, remodel — jangan tambal di SQL.
7. **Normalisasi ke 3NF, lalu tulis skema** — DDL hanya setelah ERD tervalidasi.
8. **Uji dengan query nyata** — seed data realistis, jalankan hot query, `EXPLAIN ANALYZE`, perbaiki model/index sebelum rilis.
9. **DDL lewat migrasi berversi** — file migrasi di git, diterapkan berurutan, dicatat di history table.

Detail tiap langkah: `references/planning-checklist.md`.

## Aturan default (decision rules)

- **Greenfield → PostgreSQL.** Pilih MySQL bila stack/hosting/tim sudah MySQL, atau produknya memang menuntut MySQL (WordPress/LAMP, Vitess/PlanetScale). Lihat `references/comparison.md`.
- **Target normalisasi: 3NF.** Denormalisasi hanya untuk bottleneck read yang terukur, dengan mekanisme sinkronisasi yang bernama. Urutan perbaikan sebelum denormalisasi: baca execution plan → tambah index (termasuk covering) → perbaiki query → update statistik → cache → materialised view. Lihat `references/normalization.md`.
- **PK internal: `BIGINT GENERATED ALWAYS AS IDENTITY` (PG) / `BIGINT AUTO_INCREMENT` (MySQL).** PK publik/terdistribusi: UUIDv7/ULID. Jangan pakai UUIDv4 acak sebagai clustered PK di beban tulis besar. Jangan pakai natural key (email, SKU) sebagai PK — pakai surrogate PK + `UNIQUE` pada natural key. Lihat `references/datatypes-mysql-vs-pg.md`.
- **Timestamp default: `TIMESTAMPTZ` (PG) / `TIMESTAMP` + disiplin UTC (MySQL).** Uang: `NUMERIC(19,4)` / `DECIMAL(19,4)` atau integer cents. JSON: PG `JSONB`, MySQL `JSON`.
- **Tulis `ON DELETE` secara eksplisit di setiap FK.** Default paling aman `NO ACTION`/`RESTRICT`; `CASCADE` hanya untuk anak yang dimiliki penuh (mis. `order_items`). Tipe FK harus sama persis dengan PK yang dirujuk. PG tidak meng-index FK otomatis — index semua kolom FK. Lihat `references/datatypes-mysql-vs-pg.md`.
- **Naming: lowercase `snake_case` di mana-mana.** Tabel kata benda singular atau plural — pilih satu, jangan campur. PK `id`, FK `<tabel>_id`. Hindari reserved word (`user` → `app_user`, `order` → `sales_order`). Maksimal 63 karakter (batas PG).
- **Index: B-tree adalah default.** Composite ikut aturan leftmost-prefix; kolom equality dulu, range/sort terakhir. Partial index dan expression index adalah keunggulan PG; MySQL tidak punya partial index. Jangan index tabel kecil, kolom low-cardinality sendirian, atau kolom yang tidak pernah difilter/join/sort. Baca `EXPLAIN ANALYZE` dari bawah; `Seq Scan` di tabel besar adalah red flag. Lihat `references/indexing.md`.
- **N:N selalu lewat junction table sebagai entitas nyata** (composite PK `(a_id, b_id)` + dua FK + index pada FK kedua), karena bisnis pasti minta kolom tambahan di relasi itu. **Hindari relasi polimorfik** (`commentable_type` + `commentable_id`); pakai tabel terpisah per parent atau exclusive arc. Lihat `references/relationships.md`.
- **Soft delete** (`deleted_at`) bila restore/audit penting; pakai partial unique index supaya baris terhapus tidak memblokir pemakaian ulang email. **Hard delete** bila data adalah liabilitas (privasi) atau storage penting. Lihat `references/relationships.md`.
- **Urutan optimasi performa:** perbaiki query → index → `EXPLAIN (ANALYZE, BUFFERS)` → cache (cache-aside, TTL + jitter, delete-on-write) → read replica → partisi → sharding terakhir. Jangan cache sebagai pengganti index yang hilang. Lihat `references/anti-patterns.md`.
- **Transaksi:** default isolation PG `READ COMMITTED`, MySQL/InnoDB `REPEATABLE READ`. Lost update diatasi dengan atomic `UPDATE … SET count = count + 1`, `SELECT … FOR UPDATE`, atau kolom `version` optimistis. Deadlock: retry seluruh transaksi dengan backoff; jangan `WITH (NOLOCK)`. Lihat `references/transactions.md`.
- **Migrasi berversi, jangan DDL manual di produksi.** Jangan edit migrasi yang sudah teraplikasi — perbaiki ke depan dengan migrasi baru. Perubahan backward-compatible dulu (tambah kolom nullable → backfill → tambah NOT NULL/constraint). Lihat `references/transactions.md`.
- **Keamanan:** jangan pernah pakai `root`/`postgres` untuk aplikasi. Satu user per service, least-privilege, peran terpisah (aplikasi DML, migrasi DDL khusus CI, reporting read-only). Prepared statement di semua query. DB jangan terekspos ke internet publik; wajib TLS. Lihat `references/security-backup.md`.
- **Backup yang belum pernah di-restore hanyalah harapan.** Dump logis + PITR (WAL/binlog). Tentukan RPO/RTO per sistem. Lihat `references/security-backup.md`.

## Peta file

Baca file detail sesuai topik — jangan ulangi isinya di sini.

| Topik | File |
|---|---|
| Perencanaan, pilih engine, tools ERD, checklist validasi | `references/planning-checklist.md` |
| Normalisasi 1NF/2NF/3NF/BCNF + denormalisasi | `references/normalization.md` |
| Tipe data, PK, FK, constraint, naming | `references/datatypes-mysql-vs-pg.md` |
| Index dan cara baca EXPLAIN | `references/indexing.md` |
| Relasi, junction table, polymorphic, soft delete | `references/relationships.md` |
| Anti-pattern query, pooling, partisi, replika, cache | `references/anti-patterns.md` |
| ACID, isolation level, deadlock, migrasi | `references/transactions.md` |
| Least privilege, SQL injection, backup, enkripsi | `references/security-backup.md` |
| Perbandingan MySQL vs PostgreSQL | `references/comparison.md` |
| Dokumentasi resmi, tutorial, YouTube | `references/resources.md` |
| Contoh skema toko online PostgreSQL | `examples/ecommerce-postgresql.sql` |
| Contoh skema toko online MySQL 8.4 | `examples/ecommerce-mysql.sql` |
| Contoh skema SaaS multi-tenant + RLS | `examples/saas-multitenant-postgresql.sql` |
| Template migrasi V1 (Flyway-style) | `templates/migration-v1__init.sql` |
| Starter ERD (DBML, dbdiagram.io) | `templates/erd.dbml` |

## Status validasi

Contoh SQL di repo ini **sudah diparse dengan sqlglot 30.35.0 (29 Nov 2026, 0 error, 46 statement) tapi belum dijalankan di database live**. Sebelum dipakai produksi, jalankan di PostgreSQL 18/19 dan MySQL 8.4. Detail: `README.md`.
