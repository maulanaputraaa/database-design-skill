# Perencanaan Database — Proses, Pemilihan Engine, Tools ERD

Prinsip utama: **proses dulu, SQL belakangan.** Kumpulkan kebutuhan → entitas/atribut → relasi/kardinalitas → ERD logis → validasi → model fisik (tipe, naming, index, partisi) → DDL lewat migrasi berversi → uji dengan query nyata. Perlakukan ERD seperti kode: versikan di git.

## 1. Proses 9–10 langkah

Disintesis dari Redgate, Junaid Shaukat (contoh WorkSync/PostgreSQL), dan Viz-Read.

1. **Kumpulkan kebutuhan bisnis** — wawancara pengguna akhir, bukan hanya manajer; petakan workflow harian; tulis: data apa yang harus disimpan, aksi apa yang dilakukan pengguna, apa yang harus diambil. Kebutuhan yang samar = redesign tanpa ujung.
2. **Pahami roadmap** — apa yang akan berubah (tipe entitas baru, skala, reporting, multi-tenancy)? Rancang untuk 1–2 langkah berikutnya yang sudah diketahui, bukan semua hipotesis.
3. **Identifikasi entitas & atribut** — pindai kebutuhan, cari kata benda; simpan hanya kata benda yang butuh disimpan dan punya identitas unik. Setiap entitas wajib punya PK. Tambah kolom audit sejak awal (`created_at`, `updated_at`, `created_by`/`updated_by`, `deleted_at` bila soft delete dipakai).
4. **Petakan relasi & kardinalitas** — 1:1, 1:N, N:N (lihat `relationships.md`); tentukan arah FK dan perilaku `ON DELETE` secara eksplisit untuk setiap FK.
5. **Gambar ERD logis** — konseptual (entitas bisnis, tanpa tipe DB) → logis (tabel/kolom/tipe, key) → fisik (tipe khusus target DB, naming, index, partisi). Pakai notasi Crow's Foot; validasi naming, keunikan, dan PK per entitas.
6. **Validasi terhadap kebutuhan** — telusuri tiap user story/query lewat model: bisakah dijawab tanpa join yang patologis? Kalau tidak, remodel — jangan tambal di SQL.
7. **Normalisasi (lihat `normalization.md`), lalu tulis skema** — DDL hanya setelah ERD tervalidasi.
8. **Uji dengan query nyata** — seed data realistis, jalankan hot query aplikasi, `EXPLAIN ANALYZE` (lihat `indexing.md`), perbaiki model/index sebelum rilis.
9. **DDL lewat migrasi (lihat `transactions.md`), versikan ERD + migrasi di git.**

Sumber: https://www.red-gate.com/blog/steps-in-database-design/ (10 langkah) · https://www.junaidshaukat.com/blog/database-design-guide (9 langkah + contoh PostgreSQL WorkSync) · https://www.viz-read.com/from-requirements-to-erd-practical-translation-process/

## 2. Memilih MySQL vs PostgreSQL

| Kalau kamu butuh… | Pilih |
|---|---|
| Greenfield SaaS, query kompleks/analitik, integritas ketat, JSONB, GIS, vector search, row-level security, migrasi transaksional | **PostgreSQL** (default yang lebih aman) |
| WordPress / LAMP / PHP legacy, hosting/tim MySQL yang sudah ada, read PK sederhana bervolume tinggi, sharding Vitess/PlanetScale | **MySQL** |
| Keduanya bisa (sebagian besar aplikasi CRUD) | Pilih yang bisa dioperasikan timmu; pindah engine belakangan lebih mahal daripada selisih fiturnya |

Kutipan bukti: "choose PostgreSQL for a new application unless you have a specific reason not to… Choose MySQL when your team, hosting, or tooling is already built around it, when you want Vitess-style sharding, or when you run software that expects it, such as WordPress" — https://www.dbpro.app/blog/postgresql-vs-mysql. Kesimpulan sama di https://estuary.dev/blog/postgresql-vs-mysql-differences-use-cases/ dan https://olake.io/compare/postgres-vs-mysql/. Perbandingan lengkap: `comparison.md`.

**Versi yang dipakai (Nov 2026):** PostgreSQL 15–19 didukung, 19 terbaru (rilis 19 Nov 2026), 14 EOL 12 Nov 2026; MySQL 8.4 LTS (Premier sampai Apr 2029) dan 9.7 LTS (Apr 2026, Premier sampai Apr 2034); 8.0 EOL Apr 2026 — rencanakan upgrade bila masih di 8.0. Sumber: https://pg.edu.rich/en/docs/reference/postgresql-vs-mysql · https://olake.io/compare/postgres-vs-mysql/

## 3. Tools ERD

| Tool | Cara skema masuk | Paling cocok untuk | Biaya / lisensi |
|---|---|---|---|
| **draw.io (diagrams.net)** | Digambar tangan, atau paste `CREATE TABLE` | Sketsa whiteboard gratis, tanpa sign-up, tanpa ikatan DB | Gratis |
| **dbdiagram.io** | Kode DBML yang diketik, atau import SQL | Text-to-diagram cepat, bisa dibagikan, export SQL; tier gratis 10 diagram | Tier gratis; Pro mulai ~$8–9/bulan |
| **MySQL Workbench** | Reverse-engineer DB MySQL live; forward-engineer EER → DDL | Modelling khusus MySQL | Community Edition gratis (GPL); Workbench 26 menggantikan 8.0 |
| **pgAdmin** | ERD Tool pada DB/skema/tabel PostgreSQL; Generate SQL → Query Tool | Khusus PostgreSQL; gratis/open source | Gratis (lisensi PostgreSQL) |
| **DBeaver** | Membaca semua DB JDBC; diagram ER per skema/tabel | Multi-DB client + ERD dalam satu tool | Community gratis (Apache 2.0); diagram read-only di Community, bisa diedit di Enterprise/Ultimate |
| **pgModeler** (spesialis PG) | Dirancang di tool; reverse-engineer/diff di Plus | Modelling PostgreSQL mendalam | Source gratis (GPLv3); binary jadi berbayar (Plus) |
| DbSchema / DrawSQL / ChartDB | Koneksi live / SQL dump / output query | Diagram harus tetap sinkron dengan DB live | Tier gratis terbatas |

Sumber: https://dbschema.com/blog/design/best-er-diagram-tools-2026/ ("sketsa untuk diskusi whiteboard: dbdiagram.io atau draw.io; satu engine saja: MySQL Workbench untuk MySQL, pgModeler untuk PostgreSQL") · https://DbSchema.com/blog/dbschema-features/database-diagrams-tool/ (dicek vendor 12 Nov 2026) · https://www.skemato.com/blog/best-database-design-tools-comparison-2025

Starter DBML siap pakai ada di `templates/erd.dbml`.

## 4. Checklist validasi ERD

Jalankan checklist ini sebelum menulis DDL apa pun:

- [ ] Semua entitas dari kebutuhan terdaftar; tidak ada entitas tanpa identitas unik.
- [ ] Setiap entitas punya PK (satu, jelas, stabil).
- [ ] Setiap relasi punya FK dengan `ON DELETE` eksplisit (lihat `datatypes-mysql-vs-pg.md` §3).
- [ ] Naming konsisten dengan konvensi yang dipilih (lihat `datatypes-mysql-vs-pg.md` §5).
- [ ] Tidak ada reserved word sebagai nama tabel/kolom (`user`, `order`).
- [ ] Kolom audit ada (`created_at`, `updated_at`; `deleted_at` bila soft delete).
- [ ] Normalisasi minimal 3NF — atau ada catatan alasan denormalisasi (lihat `normalization.md`).
- [ ] Setiap user story/query bisa dijawab tanpa join patologis — telusuri satu per satu.
- [ ] N:N sudah jadi junction table sebagai entitas (bukan `@ManyToMany` tersembunyi ORM).
- [ ] Tidak ada relasi polimorfik (`*_type` + `*_id` tanpa FK).
- [ ] File `.dbml` (dbdiagram.io) atau `.drawio` tersimpan di git di samping migrasi.
