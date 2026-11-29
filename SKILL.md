---
name: database-design
description: Design MySQL and PostgreSQL databases from scratch: planning process, ERD, 3NF normalization, data types, primary key, indexing, relationships, performance anti-patterns, transactions & migrations, security & backup. Use when the user asks for a new database design, a schema review, choosing MySQL vs PostgreSQL, or fixing slow queries.
---

# database-design

## Overview

This skill guides relational database design from scratch to migration-ready: gather requirements → map entities and relationships → draw the ERD → normalize to 3NF → write the schema (data types, PK, FK, constraints, indexes) → test with real queries → ship via versioned migrations. Applies to MySQL 8.4 LTS / 9.7 LTS and PostgreSQL 17–19. MySQL 8.0 is end-of-life (Apr 2026); do not use it for new projects.

## When to Use

- The user asks for a new database design (application, online store, SaaS, etc.).
- The user asks for a review or fix of an existing schema.
- The user is unsure whether to choose MySQL or PostgreSQL.
- The user complains about slow queries, deadlocks, or messy migrations.
- The user asks for example schemas, ERDs, or migration templates.

## Workflow — 9 steps

1. **Gather business requirements** — interview end users, map daily workflows, write down what must be stored, done, and retrieved.
2. **Understand the roadmap** — design for the next 1–2 known steps, not every hypothesis.
3. **Identify entities & attributes** — nouns that need storing and have a unique identity. Every entity must have a PK. Add audit columns from the start (`created_at`, `updated_at`, `deleted_at` if soft delete).
4. **Map relationships & cardinality** — 1:1, 1:N, N:N; set the FK direction and `ON DELETE` explicitly for every FK.
5. **Draw the logical ERD** — conceptual → logical → physical. Crow's Foot notation. Version the ERD like code.
6. **Validate against requirements** — trace each user story/query through the model. If it cannot be answered without a pathological join, remodel — do not patch it in SQL.
7. **Normalize to 3NF, then write the schema** — DDL only after the ERD is validated.
8. **Test with real queries** — seed realistic data, run hot queries, `EXPLAIN ANALYZE`, fix the model/index before release.
9. **DDL via versioned migrations** — migration files in git, applied in order, recorded in a history table.

Details for each step: `references/planning-checklist.md`.

## Default rules (decision rules)

- **Greenfield → PostgreSQL.** Choose MySQL if the stack/hosting/team is already MySQL, or the product genuinely requires MySQL (WordPress/LAMP, Vitess/PlanetScale). See `references/comparison.md`.
- **Normalization target: 3NF.** Denormalize only for a measured read bottleneck, with a named synchronization mechanism. Fix order before denormalizing: read the execution plan → add an index (including covering) → fix the query → update statistics → cache → materialised view. See `references/normalization.md`.
- **Internal PK: `BIGINT GENERATED ALWAYS AS IDENTITY` (PG) / `BIGINT AUTO_INCREMENT` (MySQL).** Public/distributed PK: UUIDv7/ULID. Do not use random UUIDv4 as a clustered PK under heavy write load. Do not use a natural key (email, SKU) as PK — use a surrogate PK + `UNIQUE` on the natural key. See `references/datatypes-mysql-vs-pg.md`.
- **Default timestamp: `TIMESTAMPTZ` (PG) / `TIMESTAMP` + UTC discipline (MySQL).** Money: `NUMERIC(19,4)` / `DECIMAL(19,4)` or integer cents. JSON: PG `JSONB`, MySQL `JSON`.
- **Write `ON DELETE` explicitly on every FK.** Safest default is `NO ACTION`/`RESTRICT`; `CASCADE` only for fully owned children (e.g. `order_items`). The FK type must match the referenced PK exactly. PG does not index FKs automatically — index every FK column. See `references/datatypes-mysql-vs-pg.md`.
- **Naming: lowercase `snake_case` everywhere.** Tables are singular or plural nouns — pick one, do not mix. PK `id`, FK `<table>_id`. Avoid reserved words (`user` → `app_user`, `order` → `sales_order`). Maximum 63 characters (the PG limit).
- **Index: B-tree is the default.** Composite indexes follow the leftmost-prefix rule; equality columns first, range/sort last. Partial indexes and expression indexes are PG strengths; MySQL has no partial index. Do not index small tables, a low-cardinality column on its own, or columns never used in a filter/join/sort. Read `EXPLAIN ANALYZE` from the bottom; a `Seq Scan` on a large table is a red flag. See `references/indexing.md`.
- **N:N always goes through a junction table as a real entity** (composite PK `(a_id, b_id)` + two FKs + an index on the second FK), because the business will eventually ask for extra columns on that relationship. **Avoid polymorphic relationships** (`commentable_type` + `commentable_id`); use a separate table per parent or an exclusive arc. See `references/relationships.md`.
- **Soft delete** (`deleted_at`) when restore/audit matters; use a partial unique index so deleted rows do not block reuse of an email. **Hard delete** when the data is a liability (privacy) or storage matters. See `references/relationships.md`.
- **Performance optimization order:** fix the query → index → `EXPLAIN (ANALYZE, BUFFERS)` → cache (cache-aside, TTL + jitter, delete-on-write) → read replica → partition → sharding last. Do not cache as a substitute for a missing index. See `references/anti-patterns.md`.
- **Transactions:** default isolation PG `READ COMMITTED`, MySQL/InnoDB `REPEATABLE READ`. Lost updates are fixed with an atomic `UPDATE … SET count = count + 1`, `SELECT … FOR UPDATE`, or an optimistic `version` column. Deadlock: retry the whole transaction with backoff; do not use `WITH (NOLOCK)`. See `references/transactions.md`.
- **Versioned migrations, never manual DDL in production.** Do not edit a migration that has already been applied — fix forward with a new migration. Backward-compatible changes first (add nullable column → backfill → add NOT NULL/constraint). See `references/transactions.md`.
- **Security:** never use `root`/`postgres` for the application. One user per service, least-privilege, separate roles (application DML, migration DDL for CI only, read-only reporting). Prepared statements in every query. The DB must not be exposed to the public internet; TLS is mandatory. See `references/security-backup.md`.
- **A backup that has never been restored is only a hope.** Logical dumps + PITR (WAL/binlog). Set RPO/RTO per system. See `references/security-backup.md`.

## File map

Read the detail file for the topic — do not repeat its contents here.

| Topic | File |
|---|---|
| Planning, engine choice, ERD tools, validation checklist | `references/planning-checklist.md` |
| Normalization 1NF/2NF/3NF/BCNF + denormalization | `references/normalization.md` |
| Data types, PK, FK, constraint, naming | `references/datatypes-mysql-vs-pg.md` |
| Indexes and how to read EXPLAIN | `references/indexing.md` |
| Relationships, junction tables, polymorphic, soft delete | `references/relationships.md` |
| Query anti-patterns, pooling, partitioning, replicas, cache | `references/anti-patterns.md` |
| ACID, isolation level, deadlock, migrations | `references/transactions.md` |
| Least privilege, SQL injection, backup, encryption | `references/security-backup.md` |
| MySQL vs PostgreSQL comparison | `references/comparison.md` |
| Official documentation, tutorials, YouTube | `references/resources.md` |
| Example online store schema, PostgreSQL | `examples/ecommerce-postgresql.sql` |
| Example online store schema, MySQL 8.4 | `examples/ecommerce-mysql.sql` |
| Example SaaS multi-tenant schema + RLS | `examples/saas-multitenant-postgresql.sql` |
| V1 migration template (Flyway-style) | `templates/migration-v1__init.sql` |
| ERD starter (DBML, dbdiagram.io) | `templates/erd.dbml` |

## Validation status

The example SQL in this repo **has been parsed with sqlglot 30.35.0 (29 Nov 2026, 0 errors, 46 statements) but has not been run against a live database**. Before using it in production, run it on PostgreSQL 18/19 and MySQL 8.4. Details: `README.md`.
