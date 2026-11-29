# Performance Anti-Patterns — Queries, Pooling, Partitioning, Replicas, Cache

## 1. Query anti-patterns

| Anti-pattern | Why it hurts | Fix |
|---|---|---|
| **N+1** — 1 parent query + N child queries in a loop (classic ORM) | 101 queries for 100 users | Eager loading (`joinedload` / `include` / `with`), one `JOIN`, or a batch `WHERE id IN (…)` (DataLoader pattern). Detection: query logging; >10 queries per request = red flag |
| **`SELECT *`** | Reads all columns (I/O, memory, network), blocks covering/index-only scan | Write columns out explicitly |
| **Function on an indexed column** — `WHERE LOWER(email)=…`, `WHERE YEAR(created_at)=2026`, `WHERE DATE(created_at)='…'` | Non-sargable: B-tree cannot seek → full scan | Sargable range (`created_at >= '2026-01-01' AND < '2027-01-01'`), or expression index `CREATE INDEX … ON users (LOWER(email))` |
| **Leading wildcard** `LIKE '%term'` | B-tree cannot seek on a suffix | Full-text search (tsvector/GIN, FULLTEXT) or `pg_trgm` |
| **Deep `OFFSET` pagination** — `OFFSET 100000` | Scans + discards 100 thousand rows | Keyset (cursor) pagination: `WHERE (created_at, id) < (?, ?) ORDER BY created_at DESC, id DESC LIMIT 20` |
| **Unbounded join / no `LIMIT`** | Millions of rows filtered in application memory | `WHERE` + `LIMIT` in the DB |
| **FK without an index** | Full table lock/scan on parent `DELETE`/`UPDATE` | Index every FK (PG does not index them automatically) |
| **`ORDER BY RANDOM()`**, `SELECT DISTINCT` to cover a bad join, implicit type cast that defeats an index | Hidden full scan/sort | Fix the join/cast; sample some other way |

Source: https://middleware.io/blog/database-optimization/ · https://www.heptiq.com/blog/sql-query-optimization-indexing (top-5 anti-patterns + PgBouncer mechanism + partitioning)

## 2. Connection pooling

- A new PG connection is expensive (backend process fork + memory + SSL handshake). A pooler is mandatory at large scale / serverless (hundreds of function instances × direct connections = crash).
- **PostgreSQL:** PgBouncer (transaction mode for serverless/high connections; note: prepared statements + transaction pooling mode interact badly — use `max_prepared_statements` / session mode or disable server-side prepare); practical pool-size rule `pool_size = (core_count × 2) + effective_spindle_count`, generally 10–20 per application instance; set `idle_in_transaction_session_timeout = '30s'`; monitor `pg_stat_activity`.
- **MySQL:** `max_connections` sized to RAM (~10 MB per connection); ProxySQL for multiplexing.
- Never hold a connection (or a transaction) across a network call.

Source: https://www.heptiq.com/blog/sql-query-optimization-indexing · https://middleware.io/blog/database-optimization/ · https://verified-skill.com/skills/lua2147/claude-toolkit-catalog/database-optimization (pool formula, PgBouncer/ProxySQL, replica routing)

## 3. Partitioning

- **When:** table >50–100 GB, or old data must be dropped quickly (drop partition vs `DELETE`), or time-series pruning helps. Not the first optimization.
- **PostgreSQL:** declarative `PARTITION BY RANGE (created_at)` (time-series: monthly/quarterly partitions) or `PARTITION BY HASH (user_id)` (even distribution); PG 17+ incremental base backup interacts with partitions via `pg_basebackup --incremental`.
- **MySQL:** `PARTITION BY RANGE (YEAR(created_at))` / `HASH`, with partition pruning; keep the partition count moderate.
- The partition key must be part of the PK/unique constraint in both engines — design this when the schema is created, not as an afterthought.

## 4. Read replica

- Send `SELECT` to the replica, writes to the primary; **never read-after-write from the replica** for consistency-critical reads (replication lag is generally 10–100 ms); use connection-level routing, not per-query hacks.
- Replicas solve read scale, not write scale; they add lag monitoring and failover complexity. Use only after queries/indexes are clean. Sharding (Vitess/Citus) only after replicas + partitioning are exhausted.

Source: https://middleware.io/blog/database-optimization/ ("Caching, read replicas, and partitioning can solve performance problems at scale, but they add complexity. Use them only after queries and indexes are clean. Avoid sharding until simpler scaling options are exhausted.")

## 5. Caching strategy

- **Default: cache-aside (lazy loading)** — the app checks the cache (Redis/Memcached) → miss → query DB → `SET key value EX <TTL>` → return. Writes go to the DB, then **delete** (do not update) the cache key — deleting converges; updating can leave stale values when two writers race.
- **TTL + jitter:** do not use a rigid 60-minute TTL for every key (avalanche/thundering herd); use e.g. a random 55–65 minutes. TTL bounds staleness without coordination.
- **Write-through** (cache + DB in sync) vs **write-back/behind** (cache first, async flush — fast but data is lost if Redis dies before the flush; never use for money/orders) vs **write-around** (writes bypass the cache; a row only gets cache space when it is actually read — the best default together with cache-aside for read-heavy workloads).
- **Invalidation:** explicit delete on write (with delayed double-delete / versioned value / lease to fix the stale-set race: a slow reader can refill the old value after the writer deleted the key); or CDC from the DB log (MySQL binlog / PG logical replication via Debezium) so every committed change invalidates in commit order.
- **What to cache first:** hot, read-heavy, slowly changing lookups (reference data, product/category pages, user sessions/profiles); never cache as a substitute for a missing index.

Source: https://www.hackingnote.com/en/system-design/caching/ · https://engineering-atlas.hogivano.dev/l/sd/cache-invalidation/ · https://medium.com/@simplyharsha/everything-i-wish-i-knew-about-caching-before-my-database-died-b4965e0c240c
