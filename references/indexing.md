# Indexing — Jenis Index, Composite, Covering, Partial, dan Cara Baca EXPLAIN

## 1. Jenis index

| Index | Engine | Paling cocok untuk |
|---|---|---|
| **B-tree (default)** | Keduanya | Equality (`=`), range (`<, >, BETWEEN, IN`), `ORDER BY`, prefix `LIKE 'abc%'`, PK/FK/UNIQUE. "The right choice the overwhelming majority of the time." |
| Hash | PG (semua), MySQL (MEMORY saja) | Equality saja; tanpa sorting/range |
| **GIN** | PG | JSONB containment (`@>`, `?`), array, full-text (`tsvector`) |
| **GiST** | PG | Geometri/geografi (PostGIS), range, full-text (alternatif GIN) |
| BRIN | PG | Tabel sangat besar yang terurut alami (time-series) — index mungil |
| SP-GiST | PG | Struktur non-balanced (range IP, telepon) |
| FULLTEXT | MySQL | `MATCH … AGAINST` pada `TEXT/VARCHAR` |
| Spatial (R-tree) | MySQL | Tipe spatial |

PG punya enam tipe index yang terdokumentasi; MySQL punya B-tree, hash (MEMORY), FULLTEXT, spatial. Sumber: https://panelica.com/index.php/blog/mysql-or-postgresql-workload-decision-guide-2026 (tabel tipe index)

## 2. Composite, covering, partial, expression

- **Composite (multi-kolom): aturan leftmost-prefix.** `(customer_id, created_at)` melayani `WHERE customer_id = ?` dan `WHERE customer_id = ? AND created_at > ?`, tapi **tidak** `WHERE created_at > ?` sendirian. **Aturan: kolom equality dulu, kolom range/sort terakhir** — mis. `(tenant_id, status, created_at DESC)`.
  ```sql
  CREATE INDEX idx_orders_customer_date ON orders (customer_id, created_at);
  ```
- **Covering index / index-only scan:** sertakan semua kolom yang dibutuhkan query supaya DB tidak pernah menyentuh heap/tabel.
  ```sql
  -- PostgreSQL 11+
  CREATE INDEX idx_users_status_covering ON users (status) INCLUDE (email, full_name);
  -- MySQL: tambahkan kolom sebagai trailing key column
  ```
  Verifikasi dengan `EXPLAIN ANALYZE` — cari `Index Only Scan` / `Heap Fetches: 0`.
- **Partial index (hanya PostgreSQL):** index hanya baris yang kamu query.
  ```sql
  CREATE INDEX idx_orders_pending ON orders (created_at) WHERE status = 'pending';
  CREATE UNIQUE INDEX idx_customers_email_live ON customers (lower(email)) WHERE deleted_at IS NULL; -- soft-delete (lihat relationships.md)
  ```
  `WHERE` query harus cocok dengan predikat index, atau planner tidak akan memakainya. MySQL tidak punya partial index (pakai generated column / functional index sebagai workaround).
- **Expression / functional index:** `CREATE INDEX idx_users_email_lower ON users (LOWER(email));` — perbaikan saat kamu wajib memfilter `LOWER(email)` (lihat anti-pattern di `anti-patterns.md`). PG: ekspresi penuh; MySQL: functional index (terbatas).
- **Full-text:** PG `tsvector` + GIN (stemming, ranking `ts_rank()`, language config, `setweight()` judul A / body B, generated column `GENERATED ALWAYS AS (to_tsvector('english', …)) STORED`); MySQL `FULLTEXT(title, body)` + `MATCH(title, body) AGAINST('…' IN BOOLEAN MODE)`. Caveat: MySQL mengabaikan kata <3 karakter secara default (`innodb_ft_min_token_size`), punya stopword list, tanpa stemming secara default (`running` ≠ `ran`), dan aturan 50% di natural-language mode. Untuk skala menengah, keduanya menghilangkan kebutuhan Elasticsearch; PG "meaningfully better out of the box" untuk relevansi Bahasa Inggris.
  Sumber: https://www.mironsoft.de/en/blog/sql-full-text-search-standard-vs-proprietary · https://sameralqaisi.me/databases/mysql-and-postgresql/full-text-search-in-relational-databases/ · https://pilotbase.pro/articles/full-text-search-postgres-tsvector-mysql-fulltext-sqlite-fts5

## 3. Kapan TIDAK index

- Tabel kecil (planner tetap seq-scan — dan itu lebih cepat).
- Kolom low-cardinality / low-selectivity sendirian (mis. boolean `is_active`, `gender`) — kecuali sebagai partial index atau kolom terdepan composite untuk satu hot query spesifik.
- Tabel write-heavy dengan banyak index — setiap `INSERT/UPDATE/DELETE` harus memperbarui semua index.
- Kolom yang tidak pernah difilter/join/sort; index duplikat/redundan (composite `(a,b)` sudah mencakup single-column `(a)`).
- Key JSON acak / yang tidak pernah di-query.

## 4. EXPLAIN / EXPLAIN ANALYZE

```sql
EXPLAIN ANALYZE SELECT * FROM orders WHERE customer_id = 12345;
EXPLAIN (ANALYZE, BUFFERS) SELECT id, total_cents FROM orders
  WHERE tenant_id = 42 AND status = 'paid' ORDER BY created_at DESC;
```

- Baca dari bawah ke atas. Red flag: `Seq Scan` di tabel besar (>10 ribu baris), `Sort` tanpa index, nested loop dengan row count tinggi, estimasi vs aktual baris yang jauh menyimpang (statistik basi → jalankan `ANALYZE`).
- `EXPLAIN` saja menampilkan plan/biaya; `EXPLAIN ANALYZE` benar-benar menjalankan query dan menampilkan waktu nyata. `BUFFERS` menampilkan `shared hit` vs `shared read` — waktu saja menyesatkan saat tabel sedang hangat di RAM.
- Di produksi PG, buat index dengan `CREATE INDEX CONCURRENTLY` (tanpa exclusive write lock).
- MySQL: `EXPLAIN` / `EXPLAIN ANALYZE` (8.0.18+); `EXPLAIN FORMAT=JSON` untuk detail.

Sumber: https://dev.to/vivekdraxlr/sql-indexes-explained-write-queries-that-dont-make-your-database-cry-2g7d · https://dev.to/akshay_gupta/postgresql-indexing-deep-dive-choosing-the-right-index-239c ("an index is an offer, not a command — the planner compares cost vs seq scan") · https://www.cyberangles.org/postgresql-tutorial/postgresql-indexing-explained-best-practices-for-faster-queries/ · https://ez4code.com/guides/sql-indexing-query-plans · resmi: https://postgresql.org/docs/current/indexes.html (dibuka 2026-11-29: "indexes also add overhead… so they should be used sensibly")
