# Indexing — Index Types, Composite, Covering, Partial, and How to Read EXPLAIN

## 1. Index types

| Index | Engine | Best for |
|---|---|---|
| **B-tree (default)** | Both | Equality (`=`), range (`<, >, BETWEEN, IN`), `ORDER BY`, prefix `LIKE 'abc%'`, PK/FK/UNIQUE. "The right choice the overwhelming majority of the time." |
| Hash | PG (all), MySQL (MEMORY only) | Equality only; no sorting/range |
| **GIN** | PG | JSONB containment (`@>`, `?`), array, full-text (`tsvector`) |
| **GiST** | PG | Geometry/geography (PostGIS), range, full-text (GIN alternative) |
| BRIN | PG | Very large naturally ordered tables (time-series) — tiny index |
| SP-GiST | PG | Non-balanced structures (IP ranges, phone numbers) |
| FULLTEXT | MySQL | `MATCH … AGAINST` on `TEXT/VARCHAR` |
| Spatial (R-tree) | MySQL | Spatial types |

PG has six documented index types; MySQL has B-tree, hash (MEMORY), FULLTEXT, spatial. Source: https://panelica.com/index.php/blog/mysql-or-postgresql-workload-decision-guide-2026 (index type table)

## 2. Composite, covering, partial, expression

- **Composite (multi-column): leftmost-prefix rule.** `(customer_id, created_at)` serves `WHERE customer_id = ?` and `WHERE customer_id = ? AND created_at > ?`, but **not** `WHERE created_at > ?` alone. **Rule: equality columns first, range/sort columns last** — e.g. `(tenant_id, status, created_at DESC)`.
  ```sql
  CREATE INDEX idx_orders_customer_date ON orders (customer_id, created_at);
  ```
- **Covering index / index-only scan:** include every column the query needs so the DB never touches the heap/table.
  ```sql
  -- PostgreSQL 11+
  CREATE INDEX idx_users_status_covering ON users (status) INCLUDE (email, full_name);
  -- MySQL: add columns as trailing key columns
  ```
  Verify with `EXPLAIN ANALYZE` — look for `Index Only Scan` / `Heap Fetches: 0`.
- **Partial index (PostgreSQL only):** index only the rows you query.
  ```sql
  CREATE INDEX idx_orders_pending ON orders (created_at) WHERE status = 'pending';
  CREATE UNIQUE INDEX idx_customers_email_live ON customers (lower(email)) WHERE deleted_at IS NULL; -- soft-delete (see relationships.md)
  ```
  The query's `WHERE` must match the index predicate, or the planner will not use it. MySQL has no partial index (use a generated column / functional index as a workaround).
- **Expression / functional index:** `CREATE INDEX idx_users_email_lower ON users (LOWER(email));` — the fix when you must filter on `LOWER(email)` (see the anti-pattern in `anti-patterns.md`). PG: full expressions; MySQL: functional index (limited).
- **Full-text:** PG `tsvector` + GIN (stemming, ranking `ts_rank()`, language config, `setweight()` title A / body B, generated column `GENERATED ALWAYS AS (to_tsvector('english', …)) STORED`); MySQL `FULLTEXT(title, body)` + `MATCH(title, body) AGAINST('…' IN BOOLEAN MODE)`. Caveat: MySQL ignores words <3 characters by default (`innodb_ft_min_token_size`), has a stopword list, no stemming by default (`running` ≠ `ran`), and the 50% rule in natural-language mode. At medium scale, both remove the need for Elasticsearch; PG is "meaningfully better out of the box" for English relevance.
  Source: https://www.mironsoft.de/en/blog/sql-full-text-search-standard-vs-proprietary · https://sameralqaisi.me/databases/mysql-and-postgresql/full-text-search-in-relational-databases/ · https://pilotbase.pro/articles/full-text-search-postgres-tsvector-mysql-fulltext-sqlite-fts5

## 3. When NOT to index

- Small tables (the planner still seq-scans — and that is faster).
- A low-cardinality / low-selectivity column alone (e.g. boolean `is_active`, `gender`) — except as a partial index or as the leading column of a composite for one specific hot query.
- Write-heavy tables with many indexes — every `INSERT/UPDATE/DELETE` must update all indexes.
- Columns never filtered/joined/sorted; duplicate/redundant indexes (composite `(a,b)` already covers single-column `(a)`).
- Random JSON keys / keys never queried.

## 4. EXPLAIN / EXPLAIN ANALYZE

```sql
EXPLAIN ANALYZE SELECT * FROM orders WHERE customer_id = 12345;
EXPLAIN (ANALYZE, BUFFERS) SELECT id, total_cents FROM orders
  WHERE tenant_id = 42 AND status = 'paid' ORDER BY created_at DESC;
```

- Read bottom to top. Red flags: `Seq Scan` on a large table (>10 thousand rows), `Sort` without an index, nested loop with high row count, estimated vs actual rows far apart (stale statistics → run `ANALYZE`).
- `EXPLAIN` alone shows the plan/cost; `EXPLAIN ANALYZE` actually runs the query and shows real time. `BUFFERS` shows `shared hit` vs `shared read` — time alone is misleading when the table is warm in RAM.
- In production PG, create indexes with `CREATE INDEX CONCURRENTLY` (no exclusive write lock).
- MySQL: `EXPLAIN` / `EXPLAIN ANALYZE` (8.0.18+); `EXPLAIN FORMAT=JSON` for detail.

Source: https://dev.to/vivekdraxlr/sql-indexes-explained-write-queries-that-dont-make-your-database-cry-2g7d · https://dev.to/akshay_gupta/postgresql-indexing-deep-dive-choosing-the-right-index-239c ("an index is an offer, not a command — the planner compares cost vs seq scan") · https://www.cyberangles.org/postgresql-tutorial/postgresql-indexing-explained-best-practices-for-faster-queries/ · https://ez4code.com/guides/sql-indexing-query-plans · official: https://postgresql.org/docs/current/indexes.html (opened 2026-11-29: "indexes also add overhead… so they should be used sensibly")
