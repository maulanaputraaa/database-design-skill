# Learning Resources — Official Documentation, Tutorials, YouTube

> Honesty note: the URLs below were copied verbatim from the research report of 29 Nov 2026. URLs marked **"verify before publication"** were not re-fetched during the research — check them before sharing. Video availability, exact durations, and YouTube subscriber counts were not verified by direct playback; video titles/IDs match the search results.

## 1. Official documentation (primary source — start here)

| Resource | URL |
|---|---|
| PostgreSQL Tutorial (official, hands-on) | https://www.postgresql.org/docs/current/tutorial.html — **opened 2026-11-29** |
| PostgreSQL Data Types (Chapter 8: json/jsonb, uuid, timestamptz) | https://www.postgresql.org/docs/15/datatype.html |
| PostgreSQL Constraints (Chapter 5.5: CHECK/NOT NULL/UNIQUE/PK/FK) | https://www.postgresql.org/docs/current/ddl-constraints.html — **opened 2026-11-29** |
| PostgreSQL Indexes (Chapter 11) | https://postgresql.org/docs/current/indexes.html — **opened 2026-11-29** |
| PostgreSQL Documentation home (current = v19) | https://www.postgresql.org/docs/current/ — *canonical base; the sub-pages above are verified entry points* |
| MySQL 8.4 Reference Manual — Tutorial | https://dev.mysql.com/doc/refman/8.4/en/tutorial.html — **opened 2026-11-29** |
| MySQL 8.4 Reference Manual home | https://dev.mysql.com/doc/refman/8.4/en/ — *canonical base; use manual search for data types, indexes, replication, backup* |
| PostGIS Documentation | https://postgis.net/documentation/ — *well-known canonical URL; not re-fetched during the research — verify before publication* |
| Flyway Documentation | https://documentation.red-gate.com/flyway — *canonical; verify before publication* |
| Prisma Migrate / Laravel Migrations | https://www.prisma.io/docs/orm/prisma-migrate ; https://laravel.com/docs/migrations — *canonical; verify before publication* |

## 2. Written tutorials / guides (reputable, free)

- PostgreSQL Tutorial (postgresqltutorial.com) — structured, practical, beginner→advanced.
- Prisma Data Guide — data modelling, transactions, indexes: https://www.prisma.io/dataguide (cited in the CUNY watch-ahead playlist, §3).
- Use The Index, Luke! (use-the-index-luke.com) — classic indexing guide (widely known; verify the URL before publication).
- The guides cited in §1–§9 of the research report (Redgate, Visual Paradigm, the Dev.to indexing deep-dive, Samer Al-Qaisi on denormalization/full-text) are all worth adding as `references/` entries.

## 3. YouTube — English

| Channel / video | Coverage | Link (verbatim from search results) |
|---|---|---|
| **freeCodeCamp.org — PostgreSQL Course for Beginners** (~3 hours, Alexandru Cristian) | PG from scratch: install + pgAdmin, SELECT/WHERE, aggregates, joins | https://www.freecodecamp.org/news/posgresql-course-for-beginners/ (article; embedded video `SpfIwlAYaKk`) |
| **freeCodeCamp.org — SQL Tutorial / Learn PostgreSQL Tutorial — Full Course for Beginners** | Full SQL + PG, including UUID PKs, constraints, joins, dates | https://www.freecodecamp.org/news/coding-programs-coding-classes-you-can-take-for-free-online/ (course list) |
| **freeCodeCamp.org — Relational Database Design – Full Course** | ER modelling, entities, relationships (first 40 minutes = ERD) | https://www.youtube.com/watch?v=26ls5lNiijk |
| **freeCodeCamp.org — MySQL Database – Full Course** | Data modelling, indexes, joins, deadlocks (MySQL) | Listed at https://www.freecodecamp.org/news/coding-programs-coding-classes-you-can-take-for-free-online/ |
| **Hussein Nasser — Relational Database ACID Transactions (Explained by Example)** | ACID / isolation, with examples | https://www.youtube.com/watch?v=pomxJOFVcQs |
| **Hussein Nasser — Database Indexing Explained (with PostgreSQL)** | Indexing internals, PG | https://www.youtube.com/watch?v=-qNSXK7s7_w |
| **Hussein Nasser (channel, @hnasr)** | Databases, backend internals, isolation, replication, sharding, pooling — long-form, engineer level | Recommended at https://data.noblerworks.com/learn/youtube/ and https://dev.to/masteringbackend/top-5-backend-development-youtube-channels-3ho |
| **CMU Database Group (Andy Pavlo)** | Full university DB course: storage, indexes, query execution, concurrency, recovery — the deepest free material | https://data.noblerworks.com/learn/youtube/ |
| **Stanford Online (Jennifer Widom)** | Conceptual DB design / database design foundations | https://github.com/theammarngp-makes/sql-engineering-handbook/blob/HEAD/Resources/youtube.md |
| **Database Star** | Schema theory, normalization, database design (applied, shorter videos) | https://learnwithpath.com/blog/best-youtube-channels-for-sql-2026 |
| **ByteByteGo** | Short animated system-design explainers (databases, caching, messaging) | https://data.noblerworks.com/learn/youtube/ |
| **Traversy Media / Programming with Mosh / Alex The Analyst / techTFQ** | SQL inside web apps; SQL for developers; analyst track; advanced SQL/interview prep | https://learnwithpath.com/blog/best-youtube-channels-for-sql-2026 |
| **Software Developer Diaries — Database Migrations Explained** | Migration concepts | https://www.youtube.com/watch?v=mMsZPZKNc4g |

Channel round-ups: https://data.noblerworks.com/learn/youtube/ · https://learnwithpath.com/blog/best-youtube-channels-for-sql-2026 (channels re-checked live 16 Aug 2026) · https://github.com/theammarngp-makes/sql-engineering-handbook/blob/HEAD/Resources/youtube.md

## 4. YouTube / courses — in Indonesian

| Resource | Coverage | Link (verbatim from search results) |
|---|---|---|
| **Programmer Zaman Now — Tutorial MySQL Database (Bahasa Indonesia)** (~6.5 hours) | Full MySQL: types, tables, PK, indexes, full-text, 1:1/1:N/N:N, joins, subqueries, transactions, locking, user management, backup/restore | https://www.youtube.com/watch?v=xYBclb-sYQ4 |
| **Programmer Zaman Now — Tutorial PostgreSQL Database (Bahasa Indonesia)** (~6 hours) | Full PG: types, sequences, constraints, indexes, full-text, relationships, transactions, locking, schemas, user management, backup/restore | https://www.youtube.com/watch?v=iEeveYoD0SA |
| **Programmer Zaman Now — Kenapa Koneksi PostgreSQL Itu Mahal?** (2026) | Why PG connections are expensive; PgBouncer transaction mode + prepared-statement pitfalls | Cited via https://www.yedapo.com/topics/postgresql (no direct video URL — search for the title on the channel) |
| **Indonesia Belajar — Tutorial Belajar Database MySQL \| MariaDB** (playlist) | Install MySQL/MariaDB, CLI + Beekeeper Studio, basic SQL | https://www.youtube.com/watch?v=D3W0ZSrXWDU (series intro) |
| **Dimas Maryanto — PostgreSQL: Pemula sampai Mahir** | PG fundamentals → intermediate → advanced (including PL/pgSQL, tuning, backup/restore, HA/replication, monitoring) | https://youtube.dimas-maryanto.com/posts/rdbms/postgresql/01-silabus-psql |
| **BuildWithAngga — SQL for Beginners: Learn SQL using MySQL and Database Design** (paid, 27 lessons, 1.63 hours) | DBMS intro, MySQL, fields/types, FK, relationships, functions, constraints, transactions, locking, user management, backup/restore | https://buildwithangga.com/kelas/sql-for-beginners-learn-sql-using-mysql-and-database-design |
| **LMS SPADA Indonesia (Kemdiktisaintek) — Kursus: Basis data** | University level: ERD (CDM/PDM), normalization, relational algebra, DDL/DML, NoSQL intro | https://lmsspada.kemdiktisaintek.go.id/course/view.php?id=4425&lang=id |
| **Kelas Terbuka** (channel, cited in the data-engineering roadmap for "Belajar Python / SQL Bahasa Indonesia") | Indonesian-language programming/SQL playlists | Mentioned in https://www.youtube.com/watch?v=C4Wf0DUX8_I (roadmap video; no direct channel URL — search "Kelas Terbuka" on YouTube) |
