# Anti-Pattern Performa — Query, Pooling, Partisi, Replika, Cache

## 1. Anti-pattern query

| Anti-pattern | Kenapa merugikan | Perbaikan |
|---|---|---|
| **N+1** — 1 query parent + N query anak dalam loop (klasik ORM) | 101 query untuk 100 user | Eager loading (`joinedload` / `include` / `with`), satu `JOIN`, atau batch `WHERE id IN (…)` (pola DataLoader). Deteksi: query logging; >10 query per request = red flag |
| **`SELECT *`** | Membaca semua kolom (I/O, memori, network), memblokir covering/index-only scan | Tulis kolom secara eksplisit |
| **Fungsi pada kolom terindex** — `WHERE LOWER(email)=…`, `WHERE YEAR(created_at)=2026`, `WHERE DATE(created_at)='…'` | Non-sargable: B-tree tidak bisa seek → full scan | Range sargable (`created_at >= '2026-01-01' AND < '2027-01-01'`), atau expression index `CREATE INDEX … ON users (LOWER(email))` |
| **Leading wildcard** `LIKE '%term'` | B-tree tidak bisa seek pada suffix | Full-text search (tsvector/GIN, FULLTEXT) atau `pg_trgm` |
| **Deep `OFFSET` pagination** — `OFFSET 100000` | Scan + buang 100 ribu baris | Keyset (cursor) pagination: `WHERE (created_at, id) < (?, ?) ORDER BY created_at DESC, id DESC LIMIT 20` |
| **Join tanpa batas / tanpa `LIMIT`** | Jutaan baris difilter di memori aplikasi | `WHERE` + `LIMIT` di DB |
| **FK tanpa index** | Full table lock/scan saat parent `DELETE`/`UPDATE` | Index setiap FK (PG tidak meng-index-nya otomatis) |
| **`ORDER BY RANDOM()`**, `SELECT DISTINCT` untuk menutupi join yang buruk, implicit type cast yang menggagalkan index | Full scan/sort tersembunyi | Perbaiki join/cast; sampling dengan cara lain |

Sumber: https://middleware.io/blog/database-optimization/ · https://www.heptiq.com/blog/sql-query-optimization-indexing (top-5 anti-pattern + mekanisme PgBouncer + partisi)

## 2. Connection pooling

- Koneksi PG baru itu mahal (fork proses backend + memori + SSL handshake). Pooler wajib di skala besar / serverless (ratusan instance function × koneksi langsung = crash).
- **PostgreSQL:** PgBouncer (mode transaksi untuk serverless/koneksi tinggi; catatan: prepared statement + pooling mode transaksi berinteraksi buruk — pakai `max_prepared_statements` / mode sesi atau matikan server-side prepare); aturan praktis ukuran pool `pool_size = (core_count × 2) + effective_spindle_count`, umumnya 10–20 per instance aplikasi; set `idle_in_transaction_session_timeout = '30s'`; monitor `pg_stat_activity`.
- **MySQL:** `max_connections` disesuaikan dengan RAM (~10 MB per koneksi); ProxySQL untuk multiplexing.
- Jangan pernah menahan koneksi (atau transaksi) melewati network call.

Sumber: https://www.heptiq.com/blog/sql-query-optimization-indexing · https://middleware.io/blog/database-optimization/ · https://verified-skill.com/skills/lua2147/claude-toolkit-catalog/database-optimization (rumus pool, PgBouncer/ProxySQL, routing replika)

## 3. Partitioning

- **Kapan:** tabel >50–100 GB, atau perlu membuang data lama dengan cepat (drop partisi vs `DELETE`), atau time-series pruning membantu. Bukan optimasi pertama.
- **PostgreSQL:** deklaratif `PARTITION BY RANGE (created_at)` (time-series: partisi bulanan/triwulanan) atau `PARTITION BY HASH (user_id)` (distribusi merata); PG 17+ incremental base backup berinteraksi dengan partisi via `pg_basebackup --incremental`.
- **MySQL:** `PARTITION BY RANGE (YEAR(created_at))` / `HASH`, dengan partition pruning; jaga jumlah partisi tetap moderat.
- Partition key harus menjadi bagian dari PK/unique constraint di kedua engine — rancang ini sejak skema dibuat, bukan sebagai afterthought.

## 4. Read replica

- Arahkan `SELECT` ke replika, write ke primary; **jangan pernah read-after-write dari replika** untuk read yang kritis konsistensi (replication lag umumnya 10–100 ms); pakai routing di level koneksi, bukan hack per query.
- Replika menyelesaikan skala read, bukan skala write; menambah kompleksitas monitoring lag dan failover. Pakai hanya setelah query/index bersih. Sharding (Vitess/Citus) hanya setelah replika + partisi habis.

Sumber: https://middleware.io/blog/database-optimization/ ("Caching, read replicas, and partitioning can solve performance problems at scale, but they add complexity. Use them only after queries and indexes are clean. Avoid sharding until simpler scaling options are exhausted.")

## 5. Caching strategy

- **Default: cache-aside (lazy loading)** — aplikasi cek cache (Redis/Memcached) → miss → query DB → `SET key value EX <TTL>` → kembalikan. Write masuk ke DB, lalu **hapus** (jangan update) key cache — menghapus itu konvergen; meng-update bisa meninggalkan nilai basi bila dua writer berlomba.
- **TTL + jitter:** jangan TTL kaku 60 menit untuk semua key (avalanche/thundering herd); pakai mis. 55–65 menit acak. TTL membatasi kebasian tanpa koordinasi.
- **Write-through** (cache + DB sinkron) vs **write-back/behind** (cache dulu, flush async — cepat tapi data hilang bila Redis mati sebelum flush; jangan pernah untuk uang/order) vs **write-around** (write melewati cache; sebuah baris mendapat ruang cache hanya saat benar-benar dibaca — default terbaik bersama cache-aside untuk workload read-heavy).
- **Invalidasi:** delete eksplisit saat write (dengan delayed double-delete / versioned value / lease untuk memperbaiki stale-set race: reader lambat bisa mengisi ulang nilai lama setelah writer menghapus key); atau CDC dari log DB (binlog MySQL / logical replication PG via Debezium) supaya setiap perubahan ter-commit menginvalidasi dalam urutan commit.
- **Apa yang di-cache dulu:** lookup yang panas, read-heavy, dan lambat berubah (data referensi, halaman produk/kategori, sesi/profil user); jangan pernah cache sebagai pengganti index yang hilang.

Sumber: https://www.hackingnote.com/en/system-design/caching/ · https://engineering-atlas.hogivano.dev/l/sd/cache-invalidation/ · https://medium.com/@simplyharsha/everything-i-wish-i-knew-about-caching-before-my-database-died-b4965e0c240c
