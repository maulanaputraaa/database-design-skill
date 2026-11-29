# Sumber Belajar — Dokumentasi Resmi, Tutorial, YouTube

> Catatan kejujuran: URL di bawah disalin verbatim dari laporan riset 29 Nov 2026. URL yang ditandai **"verifikasi sebelum publikasi"** tidak diambil ulang saat riset — periksa sebelum membagikan. Ketersediaan video, durasi persis, dan jumlah subscriber YouTube tidak diverifikasi lewat pemutaran langsung; judul/ID video sesuai hasil pencarian.

## 1. Dokumentasi resmi (sumber utama — mulai dari sini)

| Resource | URL |
|---|---|
| PostgreSQL Tutorial (resmi, hands-on) | https://www.postgresql.org/docs/current/tutorial.html — **dibuka 2026-11-29** |
| PostgreSQL Data Types (Bab 8: json/jsonb, uuid, timestamptz) | https://www.postgresql.org/docs/15/datatype.html |
| PostgreSQL Constraints (Bab 5.5: CHECK/NOT NULL/UNIQUE/PK/FK) | https://www.postgresql.org/docs/current/ddl-constraints.html — **dibuka 2026-11-29** |
| PostgreSQL Indexes (Bab 11) | https://postgresql.org/docs/current/indexes.html — **dibuka 2026-11-29** |
| PostgreSQL Documentation home (current = v19) | https://www.postgresql.org/docs/current/ — *canonical base; sub-halaman di atas adalah entry point terverifikasi* |
| MySQL 8.4 Reference Manual — Tutorial | https://dev.mysql.com/doc/refman/8.4/en/tutorial.html — **dibuka 2026-11-29** |
| MySQL 8.4 Reference Manual home | https://dev.mysql.com/doc/refman/8.4/en/ — *canonical base; pakai pencarian manual untuk data type, index, replication, backup* |
| PostGIS Documentation | https://postgis.net/documentation/ — *URL kanonis yang dikenal; tidak diambil ulang saat riset — verifikasi sebelum publikasi* |
| Flyway Documentation | https://documentation.red-gate.com/flyway — *kanonis; verifikasi sebelum publikasi* |
| Prisma Migrate / Laravel Migrations | https://www.prisma.io/docs/orm/prisma-migrate ; https://laravel.com/docs/migrations — *kanonis; verifikasi sebelum publikasi* |

## 2. Tutorial tertulis / panduan (bereputasi, gratis)

- PostgreSQL Tutorial (postgresqltutorial.com) — terstruktur, praktis, pemula→lanjut.
- Prisma Data Guide — data modelling, transaksi, index: https://www.prisma.io/dataguide (dikutip di playlist watch-ahead CUNY, §3).
- Use The Index, Luke! (use-the-index-luke.com) — panduan indexing klasik (dikenal luas; verifikasi URL sebelum publikasi).
- Panduan yang dikutip di §1–§9 laporan riset (Redgate, Visual Paradigm, deep-dive indexing Dev.to, Samer Al-Qaisi soal denormalisasi/full-text) semuanya layak jadi entri `references/`.

## 3. YouTube — Bahasa Inggris

| Channel / video | Cakupan | Link (verbatim dari hasil pencarian) |
|---|---|---|
| **freeCodeCamp.org — PostgreSQL Course for Beginners** (~3 jam, Alexandru Cristian) | PG dari nol: install + pgAdmin, SELECT/WHERE, agregat, join | https://www.freecodecamp.org/news/posgresql-course-for-beginners/ (artikel; embedded video `SpfIwlAYaKk`) |
| **freeCodeCamp.org — SQL Tutorial / Learn PostgreSQL Tutorial — Full Course for Beginners** | SQL penuh + PG, termasuk UUID PK, constraint, join, tanggal | https://www.freecodecamp.org/news/coding-programs-coding-classes-you-can-take-for-free-online/ (daftar kursus) |
| **freeCodeCamp.org — Relational Database Design – Full Course** | ER modelling, entitas, relasi (40 menit pertama = ERD) | https://www.youtube.com/watch?v=26ls5lNiijk |
| **freeCodeCamp.org — MySQL Database – Full Course** | Data modelling, index, join, deadlock (MySQL) | Tercantum di https://www.freecodecamp.org/news/coding-programs-coding-classes-you-can-take-for-free-online/ |
| **Hussein Nasser — Relational Database ACID Transactions (Explained by Example)** | ACID / isolation, dengan contoh | https://www.youtube.com/watch?v=pomxJOFVcQs |
| **Hussein Nasser — Database Indexing Explained (with PostgreSQL)** | Internal indexing, PG | https://www.youtube.com/watch?v=-qNSXK7s7_w |
| **Hussein Nasser (channel, @hnasr)** | Database, backend internal, isolation, replication, sharding, pooling — long-form, level engineer | Direkomendasikan di https://data.noblerworks.com/learn/youtube/ dan https://dev.to/masteringbackend/top-5-backend-development-youtube-channels-3ho |
| **CMU Database Group (Andy Pavlo)** | Kursus DB universitas penuh: storage, index, eksekusi query, concurrency, recovery — materi gratis terdalam | https://data.noblerworks.com/learn/youtube/ |
| **Stanford Online (Jennifer Widom)** | Desain DB konseptual / fondasi desain database | https://github.com/theammarngp-makes/sql-engineering-handbook/blob/HEAD/Resources/youtube.md |
| **Database Star** | Teori skema, normalisasi, desain database (aplikatif, video lebih pendek) | https://learnwithpath.com/blog/best-youtube-channels-for-sql-2026 |
| **ByteByteGo** | Explainer system-design animasi pendek (database, caching, messaging) | https://data.noblerworks.com/learn/youtube/ |
| **Traversy Media / Programming with Mosh / Alex The Analyst / techTFQ** | SQL di dalam web app; SQL untuk developer; jalur analis; SQL lanjut/persiapan interview | https://learnwithpath.com/blog/best-youtube-channels-for-sql-2026 |
| **Software Developer Diaries — Database Migrations Explained** | Konsep migrasi | https://www.youtube.com/watch?v=mMsZPZKNc4g |

Round-up channel: https://data.noblerworks.com/learn/youtube/ · https://learnwithpath.com/blog/best-youtube-channels-for-sql-2026 (channel dicek ulang live 16 Agu 2026) · https://github.com/theammarngp-makes/sql-engineering-handbook/blob/HEAD/Resources/youtube.md

## 4. YouTube / kursus — Bahasa Indonesia

| Resource | Cakupan | Link (verbatim dari hasil pencarian) |
|---|---|---|
| **Programmer Zaman Now — Tutorial MySQL Database (Bahasa Indonesia)** (~6,5 jam) | MySQL penuh: tipe, tabel, PK, index, full-text, 1:1/1:N/N:N, join, subquery, transaksi, locking, user management, backup/restore | https://www.youtube.com/watch?v=xYBclb-sYQ4 |
| **Programmer Zaman Now — Tutorial PostgreSQL Database (Bahasa Indonesia)** (~6 jam) | PG penuh: tipe, sequence, constraint, index, full-text, relasi, transaksi, locking, schema, user management, backup/restore | https://www.youtube.com/watch?v=iEeveYoD0SA |
| **Programmer Zaman Now — Kenapa Koneksi PostgreSQL Itu Mahal?** (2026) | Kenapa koneksi PG mahal; PgBouncer transaction-mode + jebakan prepared-statement | Dikutip via https://www.yedapo.com/topics/postgresql (tidak ada URL video langsung — cari judulnya di channel) |
| **Indonesia Belajar — Tutorial Belajar Database MySQL \| MariaDB** (playlist) | Install MySQL/MariaDB, CLI + Beekeeper Studio, SQL dasar | https://www.youtube.com/watch?v=D3W0ZSrXWDU (intro series) |
| **Dimas Maryanto — PostgreSQL: Pemula sampai Mahir** | PG fundamental → intermediate → advanced (termasuk PL/pgSQL, tuning, backup/restore, HA/replication, monitoring) | https://youtube.dimas-maryanto.com/posts/rdbms/postgresql/01-silabus-psql |
| **BuildWithAngga — SQL for Beginners: Learn SQL using MySQL and Database Design** (berbayar, 27 lesson, 1,63 jam) | Intro DBMS, MySQL, field/tipe, FK, relasi, function, constraint, transaksi, locking, user management, backup/restore | https://buildwithangga.com/kelas/sql-for-beginners-learn-sql-using-mysql-and-database-design |
| **LMS SPADA Indonesia (Kemdiktisaintek) — Kursus: Basis data** | Level universitas: ERD (CDM/PDM), normalisasi, aljabar relasional, DDL/DML, intro NoSQL | https://lmsspada.kemdiktisaintek.go.id/course/view.php?id=4425&lang=id |
| **Kelas Terbuka** (channel, dikutip di roadmap data-engineering untuk "Belajar Python / SQL Bahasa Indonesia") | Playlist pemrograman/SQL Bahasa Indonesia | Disebut di https://www.youtube.com/watch?v=C4Wf0DUX8_I (video roadmap; tidak ada URL channel langsung — cari "Kelas Terbuka" di YouTube) |
