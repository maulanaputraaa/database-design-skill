# Transactions and Migrations — ACID, Isolation Levels, Deadlocks, Versioned Migrations

## 1. ACID

- **Atomicity** — all or nothing; a crash/constraint failure between two `UPDATE`s rolls back the whole transaction.
- **Consistency** — constraints hold before and after (the DB, not just the application, enforces them).
- **Isolation** — concurrent transactions behave (to a configurable degree) as if serial; see §2.
- **Durability** — once committed, it survives a crash (WAL / redo log).

## 2. Isolation levels

| Level | Dirty read | Non-repeatable read | Phantom read | Write skew | Default |
|---|---|---|---|---|---|
| `READ UNCOMMITTED` | Possible | Possible | Possible | Possible | (Almost never used; PG treats it as READ COMMITTED) |
| `READ COMMITTED` | No | Possible | Possible | Possible | **PostgreSQL**, Oracle, SQL Server — snapshot per statement |
| `REPEATABLE READ` | No | No | Possible (standard); **prevented in InnoDB** via next-key locking | Possible | **MySQL / InnoDB** — snapshot from the start of the transaction |
| `SERIALIZABLE` | No | No | No | No | Opt-in; PG uses SSI (abort with `40001`, retry), MySQL turns a plain SELECT into a locking read (more blocking) |

- **Lost update** (read-modify-write in application code) can happen at READ COMMITTED and REPEATABLE READ — fix with an atomic `UPDATE … SET count = count + 1`, `SELECT … FOR UPDATE`, or an optimistic `version` column (check-and-retry). Only SERIALIZABLE (or materializing the invariant as a contended row) stops **write skew**.
- Check the current level: PG `SHOW transaction_isolation;` — MySQL `SELECT @@transaction_isolation;`

## 3. Deadlocks

- A waits for B's lock on row 2 while B waits for A's lock on row 1 → the engine detects the cycle and rolls back one victim (`deadlock detected` 40P01 / MySQL 1213 / SQL Server 1205). **The correct response: retry the whole transaction with backoff** — never use `WITH (NOLOCK)` and hope.
- Prevention: always take locks in the **same order** in every transaction; keep transactions short; never make a network call inside a transaction; use `SELECT … FOR UPDATE SKIP LOCKED` for queue-style workloads.

Source: https://www.ryuslog.com/blog/sql-transactions-acid-isolation-levels-deadlocks · https://sqlint.com/articles/transactions-and-acid-properties-explained · https://codexskills.dev/skills/databases/database-transactions/ · https://www.aicancode.org/how/backend/how-sql-transactions-work

## 4. Migrations — versioned, never manual DDL in production

**Principle:** every schema change is a versioned file in git, applied in order, recorded in a history table (`flyway_schema_history`, `alembic_version`, `django_migrations`, `schema_migrations`); deploy only applies what has not run yet. **Never edit a migration that has already been applied** (Flyway validates its checksum); fix forward with a new migration. Prefer backward-compatible changes (add nullable column → backfill → add NOT NULL/constraint) so old + new code can run during deployment. Note: PG DDL is transactional — a failed migration is rolled back; MySQL DDL has an implicit commit — a failed MySQL migration can leave a half-applied schema (MySQL 8.4 atomic DDL makes *one* statement all-or-nothing, but not a multi-statement migration).

| Tool | Style | Best for |
|---|---|---|
| **Flyway** | SQL-first, versioned `V1__create_users.sql`, `V2__…`; repeatable migration; checksum validation | Cross-language / polyglot teams; simplest mental model. Now v13 under Redgate |
| **Liquibase** | Changeset XML/YAML/JSON/SQL, rollback support, governance/validation | Regulated teams, structured changelog. Community 5.x open source; commercial tier now "Liquibase Secure" |
| **Prisma Migrate** | Schema-driven (`schema.prisma` → SQL migrations); `prisma migrate dev --create-only` to edit SQL manually (partial index / exclusion constraint) | Prisma / TypeScript projects |
| **Laravel Migrations** | PHP schema builder; `php artisan make:migration …`, `migrate`, `migrate:status`, `migrate:rollback` | Laravel / PHP |
| **Alembic** | Python, SQLAlchemy; `alembic revision --autogenerate`, `upgrade head` / downgrade | Python / SQLAlchemy |
| **Django / Rails** | Migrations generated from models, reversible where supported | Their respective frameworks |
| **Atlas / Sqitch / golang-migrate / dbmate / goose** | Declarative schema-as-code (Atlas) / dependency-aware plan (Sqitch) / lightweight CLI (golang-migrate, dbmate, goose) | Schema-as-code + CI diffing; Go services |

A starter Flyway-style V1 template is in `templates/migration-v1__init.sql`.

Source: https://www.cloudspress.com/15-open-source-database-schema-migration-tools-to-consider-in-2024/ · https://www.bytebase.com/blog/top-database-schema-change-tool-evolution/ (2026: Flyway 13, Liquibase 5.1, categories: versioned CLI / declarative / ORM-integrated / governance) · https://tutorialscenter.com/postgresql/orms-and-migrations (Prisma JSONB/array, Eloquent `jsonb`, Django `django.contrib.postgres`; "Every tool is a variation of the same loop: find which versions have run, apply the missing ones in order, record each")
