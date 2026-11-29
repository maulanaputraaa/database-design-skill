# Data Types, Primary Key, Foreign Key, Constraint, Naming — MySQL vs PostgreSQL

## 1. Data types — MySQL vs PostgreSQL

| Concept | MySQL (8.4) | PostgreSQL (17–19) |
|---|---|---|
| Auto-increment ID | `INT/BIGINT AUTO_INCREMENT` (per-table counter, no sequence) | `SERIAL/BIGSERIAL` (legacy shorthand: int + sequence + default) or **`BIGINT GENERATED ALWAYS AS IDENTITY`** (SQL standard, preferred for new code) |
| Boolean | `TINYINT(1)` (`BOOLEAN` is only an alias; `TRUE/FALSE` → 1/0, does not reject 2) | Native `BOOLEAN` (`true/false`) |
| Variable text | `VARCHAR(n)` requires a length; `TEXT` ≤65,535 bytes, `MEDIUMTEXT`/`LONGTEXT` for larger | `VARCHAR(n)` or `TEXT` — **no storage penalty for `TEXT`**, use freely; `VARCHAR` without a length = unlimited |
| Integer | `INT` (4 B), `BIGINT` (8 B); unsigned available | `integer/int` (4 B), `bigint` (8 B); no unsigned — use `bigint` above 2.1 billion |
| Money / exact decimal | `DECIMAL(p,s)` | `NUMERIC(p,s)` (same) — never use `FLOAT` for money |
| Timestamp, without TZ | `DATETIME` (1000–9999, stores what is given) | `TIMESTAMP` / `TIMESTAMP WITHOUT TIME ZONE` |
| Timestamp, with TZ | `TIMESTAMP` (converted to UTC via session TZ; **range ends 19 Jan 2038**, 32-bit) | **`TIMESTAMPTZ`** (stores UTC, displays in session TZ; the recommended default) |
| JSON | `JSON` (validated, internal binary; index via generated column / functional or multi-valued index) | `JSON` (text, exact copy) and **`JSONB`** (binary, parsed, GIN-indexable — prefer JSONB for most applications) |
| UUID | No native type; `CHAR(36)` or `BINARY(16)` (`UUID_TO_BIN()`); MySQL 8 UUID functions | Native `UUID` (16 bytes); `gen_random_uuid()` built-in (PG 13+) |
| Array / range / enum / domain | Only `ENUM`/`SET`; no arrays, ranges, domains | Native arrays (`INTEGER[]`, `TEXT[]`), ranges, enums, domains, custom types, `INET`/`CIDR` |
| Binary | `BLOB`/`LONGBLOB` | `BYTEA` |

Sources: https://devencyclopedia.com/blog/postgresql-for-mysql-developers (translation table; "New code should prefer `GENERATED ALWAYS AS IDENTITY`… `TIMESTAMPTZ`… is what you almost always actually want") · https://databasesample.com/postgresql-to-mysql · https://peatutor.com/databases/postgresql.php ("use `IDENTITY` for most tables, consider UUID when you need globally unique IDs or want to hide row counts") · official type documentation: https://www.postgresql.org/docs/15/datatype.html (`json` = textual, `jsonb` = parsed binary, `uuid` listed) · MySQL 8.4 manual (see `resources.md`).

**Rules of thumb:**

- Money → `DECIMAL/NUMERIC(19,4)` or integer cents (`BIGINT total_cents`) — pick one and document it.
- Timestamp → `TIMESTAMPTZ NOT NULL DEFAULT now()` (PG) / `TIMESTAMP DEFAULT CURRENT_TIMESTAMP` (MySQL, and use `DATETIME` for dates after 2038).
- Text → PG `TEXT` + `CHECK (char_length(x) <= N)` when there is a real business limit, not a reflexive `VARCHAR(255)`; MySQL `VARCHAR(n)` matching the real limit. (24.6% of real schemas use a reflexive `VARCHAR(255)` — https://blog.mcdview.dev/en/naming-and-typing-conventions-of-real-database-schemas/)
- JSON → only for attributes that are genuinely schemaless/variable; if a field is routinely queried/filtered, promote it to a real column or a GIN JSONB index. Never use JSON as a substitute for a junction table.

## 2. Primary key — auto-increment vs UUID vs ULID

| PK | Size | Ordering / index behavior | Created by | Leak / risk | Use for |
|---|---|---|---|---|---|
| `BIGINT IDENTITY / AUTO_INCREMENT` | 8 B | Strictly increasing; appends to the right edge of the B-tree, no page splits, best write locality | DB only | Leaks volume/growth; guessable (`/users/42`) | **Default for internal tables, single-DB applications** |
| UUIDv4 (random) | 16 B | Fully random; inserts spread across the B-tree → page splits, 50–70% page fill, buffer-pool churn (worst in a clustered InnoDB PK) | Any node, no coordination | None | Only when an opaque ID is needed without coordination and write volume is low |
| **UUIDv7** (RFC 9562, 2024) | 16 B | Time-ordered (48-bit ms timestamp prefix) → nearly sequential, good locality | Any node | Creation time | **Recommended for new distributed / public-facing tables** |
| **ULID** | 16 B (26-char Crockford Base32) | Time-ordered, lexicographically sortable | Any node | Creation time | Same as UUIDv7; shorter/more URL-friendly as text, but stored as text unless packed into binary |
| Snowflake (64-bit) | 8 B | Time + worker + sequence, mostly increasing | Any node (needs worker-ID allocation, a sane clock) | Creation time | High-QPS orders/messaging; clock-skew risk |

**Decision tree — 3 questions:** (1) Will outsiders see the ID? Yes → drop auto-increment. (2) Single DB or sharded/distributed? Sharded → do not use plain auto-increment. (3) Write-heavy + index-sensitive? Yes → Snowflake / UUIDv7 / ULID.

Sources: https://pxbo.com/en/guides/uuid-vs-snowflake/ · https://www.itefficience.com/en/article/int-uuid-ulid-database-ids ("UUIDv7… eliminates the fragmentation problem… For any new project, it is the version to favor") · https://www.yeshbe.com/blog/id-generation-strategies-for-web-apps-uuid-ulid-snowflake

**Also:** never use a natural key (email, SKU, SSN) as PK — its value changes; use a surrogate PK + `UNIQUE` on the natural key. Never use sensitive PII as a PK.

## 3. Foreign key

```sql
-- PostgreSQL
CREATE TABLE order_items (
  order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
  quantity INT NOT NULL CHECK (quantity > 0),
  PRIMARY KEY (order_id, product_id)
);
-- MySQL equivalent: BIGINT AUTO_INCREMENT PK, same REFERENCES syntax (InnoDB only)
```

- Always declare FKs in the DB (not only in the ORM); index FK columns (PG does **not** index FKs automatically — an FK without an index causes full scans/locks when the parent is DELETEd/UPDATEd; MySQL/InnoDB indexes them).
- Write `ON DELETE` explicitly every time, even when it is the default (`NO ACTION`/`RESTRICT` = safest default; `CASCADE` sparingly — only for fully owned children like `order_items`; `SET NULL` only when intentional). In real handwritten SQL, 47.5% of FKs do not declare `ON DELETE` — that is a smell at review time. Source: https://blog.mcdview.dev/en/naming-and-typing-conventions-of-real-database-schemas/
- The FK type must match the referenced PK type exactly (`bigint → bigint`, `uuid → uuid`).

## 4. Constraint

| Constraint | Purpose | Example |
|---|---|---|
| `PRIMARY KEY` | Unique identifier + NOT NULL; automatically creates a unique B-tree index; at most one per table | `id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY` |
| `FOREIGN KEY` | Referential integrity | See §3 |
| `UNIQUE` | No duplicates (PG: `NULLS NOT DISTINCT` option; multiple NULLs allowed by default) | `email TEXT NOT NULL UNIQUE` |
| `CHECK` | Per-row rule; PG: must be immutable, cannot reference other rows/tables (use a trigger/EXCLUDE/FK for cross-row rules) | `price NUMERIC CHECK (price > 0)`, `CHECK (price > discounted_price)` |
| `NOT NULL` | Column must have a value; the PG docs say: "in most database designs the majority of columns should be marked not null" | `name TEXT NOT NULL` |
| `DEFAULT` | Value when omitted | `created_at TIMESTAMPTZ NOT NULL DEFAULT now()`, `is_active BOOLEAN NOT NULL DEFAULT true` |
| `EXCLUDE` (PG only) | No overlapping ranges (e.g. bookings) | `EXCLUDE USING gist (room_id WITH =, during WITH &&)` |

Official sources (opened 2026-11-29): https://www.postgresql.org/docs/current/ddl-constraints.html — CHECK (`price > 0`), NOT NULL, UNIQUE (auto B-tree index; partial unique index for "only some rows"), PK (unique + NOT NULL, auto B-tree index; "Relational database theory dictates that every table must have a primary key… usually best to follow it"), FK sections 5.5.1–5.5.5.

## 5. Naming convention (skill rule — pick one, enforce it)

Consensus (with one dissenting view worth noting): **lowercase `snake_case` everywhere** (PG folds unquoted identifiers to lowercase; MySQL table-name case depends on the OS/`lower_case_table_names` — `snake_case` is safe on every engine). Full words, no abbreviations except those on an approved list; no reserved words (`user` → `app_user`, `order` → `sales_order`); ≤63 characters (the PG limit).

| Object | Convention | Example |
|---|---|---|
| Table | Singular noun, lowercase snake_case — *or* plural, but pick one and never mix | `order_item` (singular, DbSchema/Dev.to) — note: plural `users/orders` is also common (76–82% of real schemas are snake_case; plural is the majority in a corpus of 6,004 schemas — either is fine if consistent) |
| Column | lowercase snake_case | `unit_price`, `created_at` |
| PK column | `id` | `id` (76.4% of single-column PKs in real schemas) |
| FK column | `<referenced table, singular>_id` (role name when one table points twice: `author_id` / `reviewer_id`) | `customer_id → customers.id` |
| PK constraint | `pk_<table>` | `pk_sales_order` |
| FK constraint | `fk_<table>_<referenced>` | `fk_sales_order_customer` |
| Unique constraint/index | `uq_<table>_<column>` / `idx_<table>_<column>` | `uq_users_email`, `idx_orders_customer_date` |
| Junction table | `<table1>_<table2>` (alphabetical or domain order) | `order_items`, `student_courses` |

Sources: https://dev.to/sqemo/database-naming-conventions-a-practical-guide-for-tables-and-columns-45pm · https://dbschema.com/blog/design/database-naming-conventions/ · https://blog.mcdview.dev/en/naming-and-typing-conventions-of-real-database-schemas/ (empirical: 81.7% of tables snake_case, 76.4% of PKs named `id`, FK `<table>_id` 58.6%)

**This repo's decision:** plural tables (`users`, `orders`, `order_items`, `products`, `categories`) — consistent across all examples. The table names `user` and `order` (singular) are never used because they are reserved words.
