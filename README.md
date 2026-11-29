# database-design

A skill for designing **MySQL and PostgreSQL databases from scratch**: planning, ERDs, 3NF normalization, data types, primary keys, indexing, relationships, performance anti-patterns, transactions and migrations, security and backup. For AI agents and junior full-stack developers.

Based on web research from 29 Nov 2026 (research report: planning process, normalization, data types, indexing, relationships, performance, transactions, security, MySQL vs PostgreSQL comparison, and learning resources).

## How to use

### As an AI agent skill

Copy this folder into your agent's skill directory, for example:

```bash
# Claude Code / similar agent
cp -r database-design-skill ~/.claude/skills/database-design

# or custom skill workspace
cp -r database-design-skill ~/workspace/custom-skills/database-design
```

The agent reads `SKILL.md` first (map + default rules), then opens files in `references/` for the topic being worked on. Ready-to-use SQL examples are in `examples/`; starter templates are in `templates/`.

### As a human reference

Read `SKILL.md` for the 9-step workflow, then open files in `references/` as needed. All explanations are in English; SQL technical terms stay in English.

## Contents

```
database-design-skill/
  README.md                     # this file
  SKILL.md                      # skill map + default rules
  LICENSE                       # MIT
  references/
    planning-checklist.md       # 9-10 step process, choosing MySQL vs PG, ERD tools
    normalization.md            # 1NF/2NF/3NF/BCNF + when to denormalize
    datatypes-mysql-vs-pg.md    # data types, PK, FK, constraint, naming
    indexing.md                 # index types, composite/covering/partial, EXPLAIN
    relationships.md            # 1:1, 1:N, N:N, polymorphic, soft delete
    anti-patterns.md            # query anti-patterns, pooling, partitioning, replicas, cache
    transactions.md             # ACID, isolation level, deadlock, migrations
    security-backup.md          # least privilege, prepared statements, backup, encryption
    comparison.md               # MySQL vs PostgreSQL comparison table
    resources.md                # official documentation, tutorials, YouTube
  examples/
    ecommerce-postgresql.sql    # online store schema (PostgreSQL)
    ecommerce-mysql.sql         # online store schema (MySQL 8.4)
    saas-multitenant-postgresql.sql  # SaaS multi-tenant schema + RLS
  templates/
    migration-v1__init.sql      # Flyway-style V1 migration template
    erd.dbml                    # DBML starter for dbdiagram.io
```

## Default decisions (summary)

| Decision | Default |
|---|---|
| Greenfield database | **PostgreSQL** (17–19) — unless the stack/hosting/team is already MySQL |
| Normalization target | **3NF** for OLTP |
| Internal primary key | `BIGINT GENERATED ALWAYS AS IDENTITY` (PG) / `BIGINT AUTO_INCREMENT` (MySQL) |
| Public / distributed primary key | **UUIDv7** / ULID |
| Timestamp | `TIMESTAMPTZ` (PG) / `TIMESTAMP` + UTC discipline (MySQL) |
| Money | `NUMERIC(19,4)` / `DECIMAL(19,4)` or integer cents — pick one, document it |
| Text | PG `TEXT`, MySQL `VARCHAR(n)` matching the real limit |
| JSON | PG `JSONB`, MySQL `JSON` — only for attributes that are genuinely schemaless |
| Performance optimization order | Fix the query → index → `EXPLAIN (ANALYZE, BUFFERS)` → cache → read replica → partition → sharding last |
| Integrity | FK + CHECK/UNIQUE/NOT NULL in the database, not only in the application |
| Security | Prepared statements in every query, least-privilege application user, backups whose restore has been tested |

The details and reasoning behind each decision are in `SKILL.md` and `references/`.

## Validation status — read this first

- **The example SQL in `examples/` and `templates/` has been parsed with sqlglot 30.35.0 (29 Nov 2026, 0 errors, 46 statements) but has not been run against a live database.** Before using it in production, run it on **PostgreSQL 18/19 and MySQL 8.4**. This matches the note in the research report: no claim in this repo was executed against a real MySQL/PostgreSQL database. (Note: the RLS statements `ENABLE ROW LEVEL SECURITY` / `CREATE POLICY` were parsed by sqlglot as generic commands — their syntax is standard PostgreSQL, but their inner structure was not validated by the parser.)
- Concepts and facts from official documentation are high-confidence (the official docs were opened during research on 29 Nov 2026). Tutorial/blog claims are indexed — not re-tested against a live database.
- Some URLs in `references/resources.md` are marked **"verify before publication"** because they were not re-fetched during research (PostGIS, Flyway, Prisma, Laravel, Use The Index Luke). YouTube video availability and duration were also not verified by direct playback.
- PostgreSQL 19 (released 19 Nov 2026) and MySQL 9.7 LTS (Apr 2026) are still very new — re-check feature details against the official manual when using this repo.

## Sources

Official PostgreSQL and MySQL documentation, plus the tutorials and videos listed in `references/resources.md`. The full research report (29 Nov 2026) is the source of truth for this repo's contents.
