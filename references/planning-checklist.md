# Database Planning — Process, Engine Choice, ERD Tools

Core principle: **process first, SQL later.** Gather requirements → entities/attributes → relationships/cardinality → logical ERD → validation → physical model (types, naming, indexes, partitioning) → DDL via versioned migrations → test with real queries. Treat the ERD like code: version it in git.

## 1. The 9–10 step process

Synthesized from Redgate, Junaid Shaukat (WorkSync/PostgreSQL example), and Viz-Read.

1. **Gather business requirements** — interview end users, not only managers; map daily workflows; write down: what data must be stored, what actions users take, what must be retrieved. Vague requirements mean endless redesign.
2. **Understand the roadmap** — what will change (new entity types, scale, reporting, multi-tenancy)? Design for the next 1–2 known steps, not every hypothesis.
3. **Identify entities & attributes** — scan the requirements, look for nouns; store only nouns that need storing and have a unique identity. Every entity must have a PK. Add audit columns from the start (`created_at`, `updated_at`, `created_by`/`updated_by`, `deleted_at` if soft delete is used).
4. **Map relationships & cardinality** — 1:1, 1:N, N:N (see `relationships.md`); set the FK direction and `ON DELETE` behavior explicitly for every FK.
5. **Draw the logical ERD** — conceptual (business entities, no DB types) → logical (tables/columns/types, keys) → physical (target-DB-specific types, naming, indexes, partitioning). Use Crow's Foot notation; validate naming, uniqueness, and the PK of each entity.
6. **Validate against requirements** — trace each user story/query through the model: can it be answered without a pathological join? If not, remodel — do not patch it in SQL.
7. **Normalize (see `normalization.md`), then write the schema** — DDL only after the ERD is validated.
8. **Test with real queries** — seed realistic data, run the application's hot queries, `EXPLAIN ANALYZE` (see `indexing.md`), fix the model/index before release.
9. **DDL via migrations (see `transactions.md`), version the ERD + migrations in git.**

Sources: https://www.red-gate.com/blog/steps-in-database-design/ (10 steps) · https://www.junaidshaukat.com/blog/database-design-guide (9 steps + WorkSync PostgreSQL example) · https://www.viz-read.com/from-requirements-to-erd-practical-translation-process/

## 2. Choosing MySQL vs PostgreSQL

| If you need… | Choose |
|---|---|
| Greenfield SaaS, complex/analytical queries, strict integrity, JSONB, GIS, vector search, row-level security, transactional migrations | **PostgreSQL** (the safer default) |
| WordPress / LAMP / PHP legacy, existing MySQL hosting/team, high-volume simple PK reads, Vitess/PlanetScale sharding | **MySQL** |
| Either works (most CRUD applications) | Pick the one your team can operate; switching engines later costs more than the feature difference |

Supporting quote: "choose PostgreSQL for a new application unless you have a specific reason not to… Choose MySQL when your team, hosting, or tooling is already built around it, when you want Vitess-style sharding, or when you run software that expects it, such as WordPress" — https://www.dbpro.app/blog/postgresql-vs-mysql. Same conclusion at https://estuary.dev/blog/postgresql-vs-mysql-differences-use-cases/ and https://olake.io/compare/postgres-vs-mysql/. Full comparison: `comparison.md`.

**Versions in use (Nov 2026):** PostgreSQL 15–19 supported, 19 is the latest (released 19 Nov 2026), 14 EOL 12 Nov 2026; MySQL 8.4 LTS (Premier until Apr 2029) and 9.7 LTS (Apr 2026, Premier until Apr 2034); 8.0 EOL Apr 2026 — plan an upgrade if still on 8.0. Sources: https://pg.edu.rich/en/docs/reference/postgresql-vs-mysql · https://olake.io/compare/postgres-vs-mysql/

## 3. ERD tools

| Tool | How the schema gets in | Best for | Cost / license |
|---|---|---|---|
| **draw.io (diagrams.net)** | Hand-drawn, or paste `CREATE TABLE` | Free whiteboard sketching, no sign-up, no DB lock-in | Free |
| **dbdiagram.io** | Typed DBML code, or SQL import | Fast text-to-diagram, shareable, SQL export; free tier allows 10 diagrams | Free tier; Pro from ~$8–9/month |
| **MySQL Workbench** | Reverse-engineer a live MySQL DB; forward-engineer EER → DDL | MySQL-specific modelling | Community Edition free (GPL); Workbench 26 replaces 8.0 |
| **pgAdmin** | ERD Tool on a PostgreSQL DB/schema/table; Generate SQL → Query Tool | PostgreSQL-specific; free/open source | Free (PostgreSQL license) |
| **DBeaver** | Reads all JDBC DBs; ER diagram per schema/table | Multi-DB client + ERD in one tool | Community free (Apache 2.0); diagrams are read-only in Community, editable in Enterprise/Ultimate |
| **pgModeler** (PG specialist) | Designed in the tool; reverse-engineer/diff in Plus | Deep PostgreSQL modelling | Source free (GPLv3); prebuilt binaries paid (Plus) |
| DbSchema / DrawSQL / ChartDB | Live connection / SQL dump / query output | Diagrams that must stay in sync with the live DB | Limited free tier |

Sources: https://dbschema.com/blog/design/best-er-diagram-tools-2026/ ("whiteboard sketching for discussion: dbdiagram.io or draw.io; one engine only: MySQL Workbench for MySQL, pgModeler for PostgreSQL") · https://DbSchema.com/blog/dbschema-features/database-diagrams-tool/ (vendor-checked 12 Nov 2026) · https://www.skemato.com/blog/best-database-design-tools-comparison-2025

A ready-to-use DBML starter is in `templates/erd.dbml`.

## 4. ERD validation checklist

Run this checklist before writing any DDL:

- [ ] All entities from the requirements are listed; no entity lacks a unique identity.
- [ ] Every entity has a PK (one, clear, stable).
- [ ] Every relationship has an FK with an explicit `ON DELETE` (see `datatypes-mysql-vs-pg.md` §3).
- [ ] Naming follows the chosen convention (see `datatypes-mysql-vs-pg.md` §5).
- [ ] No reserved word is used as a table/column name (`user`, `order`).
- [ ] Audit columns exist (`created_at`, `updated_at`; `deleted_at` for soft delete).
- [ ] Normalization is at least 3NF — or the reason for denormalization is documented (see `normalization.md`).
- [ ] Every user story/query can be answered without a pathological join — trace them one by one.
- [ ] N:N is a junction table as an entity (not a hidden ORM `@ManyToMany`).
- [ ] No polymorphic relationships (`*_type` + `*_id` without an FK).
- [ ] The `.dbml` (dbdiagram.io) or `.drawio` file is stored in git alongside the migrations.
