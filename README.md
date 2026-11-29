# database-design

Skill untuk merancang database **MySQL dan PostgreSQL dari nol**: perencanaan, ERD, normalisasi 3NF, tipe data, primary key, indexing, relasi, anti-pattern performa, transaksi dan migrasi, keamanan dan backup. Untuk AI agent dan developer junior full-stack.

Berdasarkan riset web 29 Nov 2026 (laporan riset: proses perencanaan, normalisasi, tipe data, indexing, relasi, performa, transaksi, keamanan, perbandingan MySQL vs PostgreSQL, dan sumber belajar).

## Cara memakai

### Sebagai skill AI agent

Salin folder ini ke direktori skill agent kamu, misalnya:

```bash
# Claude Code / agent sejenis
cp -r database-design-skill ~/.claude/skills/database-design

# atau workspace custom skill
cp -r database-design-skill ~/workspace/custom-skills/database-design
```

Agent membaca `SKILL.md` dulu (peta + aturan default), lalu membuka file di `references/` sesuai topik yang dikerjakan. Contoh SQL siap pakai ada di `examples/`, template awal ada di `templates/`.

### Sebagai referensi manusia

Baca `SKILL.md` untuk alur kerja 9 langkah, lalu buka file `references/` sesuai kebutuhan. Semua penjelasan memakai Bahasa Indonesia; istilah teknis SQL tetap Bahasa Inggris.

## Struktur isi

```
database-design-skill/
  README.md                     # file ini
  SKILL.md                      # peta skill + aturan default
  LICENSE                       # MIT
  references/
    planning-checklist.md       # proses 9-10 langkah, pilih MySQL vs PG, tools ERD
    normalization.md            # 1NF/2NF/3NF/BCNF + kapan denormalisasi
    datatypes-mysql-vs-pg.md    # tipe data, PK, FK, constraint, naming
    indexing.md                 # jenis index, composite/covering/partial, EXPLAIN
    relationships.md            # 1:1, 1:N, N:N, polymorphic, soft delete
    anti-patterns.md            # anti-pattern query, pooling, partisi, replika, cache
    transactions.md             # ACID, isolation level, deadlock, migrasi
    security-backup.md          # least privilege, prepared statement, backup, enkripsi
    comparison.md               # tabel perbandingan MySQL vs PostgreSQL
    resources.md                # dokumentasi resmi, tutorial, YouTube
  examples/
    ecommerce-postgresql.sql    # skema toko online (PostgreSQL)
    ecommerce-mysql.sql         # skema toko online (MySQL 8.4)
    saas-multitenant-postgresql.sql  # skema SaaS multi-tenant + RLS
  templates/
    migration-v1__init.sql      # template migrasi Flyway-style V1
    erd.dbml                    # starter DBML untuk dbdiagram.io
```

## Keputusan default (ringkas)

| Keputusan | Default |
|---|---|
| Database greenfield | **PostgreSQL** (17–19) — kecuali stack/hosting/tim sudah MySQL |
| Target normalisasi | **3NF** untuk OLTP |
| Primary key internal | `BIGINT GENERATED ALWAYS AS IDENTITY` (PG) / `BIGINT AUTO_INCREMENT` (MySQL) |
| Primary key publik / terdistribusi | **UUIDv7** / ULID |
| Timestamp | `TIMESTAMPTZ` (PG) / `TIMESTAMP` + disiplin UTC (MySQL) |
| Uang | `NUMERIC(19,4)` / `DECIMAL(19,4)` atau integer cents — pilih satu, dokumentasikan |
| Teks | PG `TEXT`, MySQL `VARCHAR(n)` sesuai batas nyata |
| JSON | PG `JSONB`, MySQL `JSON` — hanya untuk atribut yang benar-benar schemaless |
| Urutan optimasi performa | Perbaiki query → index → `EXPLAIN (ANALYZE, BUFFERS)` → cache → read replica → partisi → sharding terakhir |
| Integritas | FK + CHECK/UNIQUE/NOT NULL di database, bukan hanya di aplikasi |
| Keamanan | Prepared statement di semua query, user aplikasi least-privilege, backup yang pernah diuji restore-nya |

Detail dan alasan tiap keputusan ada di `SKILL.md` dan `references/`.

## Status validasi — baca ini dulu

- **Contoh SQL di `examples/` dan `templates/` sudah diparse dengan sqlglot 30.35.0 (29 Nov 2026, 0 error, 46 statement) tapi belum dijalankan di database live.** Sebelum dipakai produksi, jalankan di **PostgreSQL 18/19 dan MySQL 8.4**. Ini sesuai catatan laporan riset: tidak ada klaim di repo ini yang dieksekusi terhadap MySQL/PostgreSQL sungguhan. (Catatan: statement RLS `ENABLE ROW LEVEL SECURITY` / `CREATE POLICY` diparse sqlglot sebagai perintah generik — sintaksnya standar PostgreSQL, tapi tidak tervalidasi struktur dalamnya oleh parser.)
- Konsep dan fakta dokumentasi resmi punya keyakinan tinggi (dokumen resmi dibuka saat riset 29 Nov 2026). Klaim tutorial/blog bersifat indeks — tidak diuji ulang di database live.
- Beberapa URL di `references/resources.md` ditandai **"verifikasi sebelum publikasi"** karena tidak diambil ulang saat riset (PostGIS, Flyway, Prisma, Laravel, Use The Index Luke). Ketersediaan dan durasi video YouTube juga tidak diverifikasi lewat pemutaran langsung.
- PostgreSQL 19 (rilis 19 Nov 2026) dan MySQL 9.7 LTS (Apr 2026) masih sangat baru — periksa ulang detail fitur ke manual resmi saat memakai repo ini.

## Sumber

Dokumentasi resmi PostgreSQL dan MySQL, ditambah tutorial dan video yang terdaftar di `references/resources.md`. Laporan riset lengkap (29 Nov 2026) adalah sumber kebenaran isi repo ini.
