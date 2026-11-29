# Tipe Data, Primary Key, Foreign Key, Constraint, Naming — MySQL vs PostgreSQL

## 1. Tipe data — MySQL vs PostgreSQL

| Konsep | MySQL (8.4) | PostgreSQL (17–19) |
|---|---|---|
| Auto-increment ID | `INT/BIGINT AUTO_INCREMENT` (counter per tabel, tanpa sequence) | `SERIAL/BIGSERIAL` (legacy shorthand: int + sequence + default) atau **`BIGINT GENERATED ALWAYS AS IDENTITY`** (standar SQL, diutamakan untuk kode baru) |
| Boolean | `TINYINT(1)` (`BOOLEAN` hanya alias; `TRUE/FALSE` → 1/0, tidak menolak 2) | `BOOLEAN` native (`true/false`) |
| Teks variabel | `VARCHAR(n)` wajib panjang; `TEXT` ≤65.535 byte, `MEDIUMTEXT`/`LONGTEXT` untuk yang lebih besar | `VARCHAR(n)` atau `TEXT` — **tidak ada penalti storage untuk `TEXT`**, pakai bebas; `VARCHAR` tanpa panjang = tak terbatas |
| Integer | `INT` (4 B), `BIGINT` (8 B); unsigned tersedia | `integer/int` (4 B), `bigint` (8 B); tidak ada unsigned — pakai `bigint` bila >2,1 miliar |
| Uang / desimal eksak | `DECIMAL(p,s)` | `NUMERIC(p,s)` (sama) — jangan pernah `FLOAT` untuk uang |
| Timestamp, tanpa TZ | `DATETIME` (1000–9999, menyimpan apa yang diberikan) | `TIMESTAMP` / `TIMESTAMP WITHOUT TIME ZONE` |
| Timestamp, dengan TZ | `TIMESTAMP` (dikonversi ke UTC via session TZ; **range berakhir 19 Jan 2038**, 32-bit) | **`TIMESTAMPTZ`** (menyimpan UTC, tampil dalam session TZ; default yang direkomendasikan) |
| JSON | `JSON` (divalidasi, biner internal; index via generated column / functional atau multi-valued index) | `JSON` (teks, salinan persis) dan **`JSONB`** (biner, terurai, bisa di-index GIN — utamakan JSONB untuk sebagian besar aplikasi) |
| UUID | Tanpa tipe native; `CHAR(36)` atau `BINARY(16)` (`UUID_TO_BIN()`); fungsi UUID MySQL 8 | `UUID` native (16 byte); `gen_random_uuid()` built-in (PG 13+) |
| Array / range / enum / domain | Hanya `ENUM`/`SET`; tanpa array, range, domain | Array native (`INTEGER[]`, `TEXT[]`), range, enum, domain, custom type, `INET`/`CIDR` |
| Biner | `BLOB`/`LONGBLOB` | `BYTEA` |

Sumber: https://devencyclopedia.com/blog/postgresql-for-mysql-developers (tabel terjemahan; "New code should prefer `GENERATED ALWAYS AS IDENTITY`… `TIMESTAMPTZ`… is what you almost always actually want") · https://databasesample.com/postgresql-to-mysql · https://peatutor.com/databases/postgresql.php ("use `IDENTITY` for most tables, consider UUID when you need globally unique IDs or want to hide row counts") · dokumentasi resmi tipe: https://www.postgresql.org/docs/15/datatype.html (`json` = tekstual, `jsonb` = biner terurai, `uuid` terdaftar) · manual MySQL 8.4 (lihat `resources.md`).

**Aturan praktis:**

- Uang → `DECIMAL/NUMERIC(19,4)` atau integer cents (`BIGINT total_cents`) — pilih satu dan dokumentasikan.
- Timestamp → `TIMESTAMPTZ NOT NULL DEFAULT now()` (PG) / `TIMESTAMP DEFAULT CURRENT_TIMESTAMP` (MySQL, dan pakai `DATETIME` untuk tanggal setelah 2038).
- Teks → PG `TEXT` + `CHECK (char_length(x) <= N)` bila ada batas bisnis nyata, bukan `VARCHAR(255)` refleks; MySQL `VARCHAR(n)` sesuai batas nyata. (24,6% skema nyata memakai `VARCHAR(255)` refleks — https://blog.mcdview.dev/en/naming-and-typing-conventions-of-real-database-schemas/)
- JSON → hanya untuk atribut yang benar-benar schemaless/variabel; bila sebuah field rutin di-query/filter, naikkan jadi kolom nyata atau index GIN JSONB. Jangan pernah pakai JSON sebagai pengganti junction table.

## 2. Primary key — auto-increment vs UUID vs ULID

| PK | Ukuran | Ordering / perilaku index | Dibuat oleh | Bocor / risiko | Pakai untuk |
|---|---|---|---|---|---|
| `BIGINT IDENTITY / AUTO_INCREMENT` | 8 B | Meningkat ketat; menempel di tepi kanan B-tree, tanpa page split, lokalitas tulis terbaik | DB saja | Membocorkan volume/pertumbuhan; bisa ditebak (`/users/42`) | **Default untuk tabel internal, aplikasi single-DB** |
| UUIDv4 (acak) | 16 B | Acak penuh; insert menyebar di B-tree → page split, page fill 50–70%, buffer-pool churn (paling buruk di clustered PK InnoDB) | Node mana pun, tanpa koordinasi | Tidak ada | Hanya bila butuh ID opaque tanpa koordinasi dan volume tulis rendah |
| **UUIDv7** (RFC 9562, 2024) | 16 B | Time-ordered (prefix timestamp 48-bit ms) → nyaris sekuensial, lokalitas bagus | Node mana pun | Waktu pembuatan | **Direkomendasikan untuk tabel baru yang terdistribusi / public-facing** |
| **ULID** | 16 B (26-char Crockford Base32) | Time-ordered, bisa di-sort leksikografis | Node mana pun | Waktu pembuatan | Sama seperti UUIDv7; lebih pendek/ramah URL sebagai teks, tapi disimpan sebagai teks kecuali dipadatkan ke biner |
| Snowflake (64-bit) | 8 B | Waktu + worker + sequence, cenderung meningkat | Node mana pun (butuh alokasi worker-ID, jam yang waras) | Waktu pembuatan | Order/messaging QPS tinggi; risiko jam mundur |

**Decision tree — 3 pertanyaan:** (1) Apakah ID akan dilihat orang luar? Ya → buang auto-increment. (2) Single DB atau sharded/terdistribusi? Sharded → jangan pakai auto-increment polos. (3) Write-heavy + sensitif index? Ya → Snowflake / UUIDv7 / ULID.

Sumber: https://pxbo.com/en/guides/uuid-vs-snowflake/ · https://www.itefficience.com/en/article/int-uuid-ulid-database-ids ("UUIDv7… eliminates the fragmentation problem… For any new project, it is the version to favor") · https://www.yeshbe.com/blog/id-generation-strategies-for-web-apps-uuid-ulid-snowflake

**Juga:** jangan pernah pakai natural key (email, SKU, SSN) sebagai PK — nilainya berubah; pakai surrogate PK + `UNIQUE` pada natural key. Jangan pernah pakai PII sensitif sebagai PK.

## 3. Foreign key

```sql
-- PostgreSQL
CREATE TABLE order_items (
  order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
  quantity INT NOT NULL CHECK (quantity > 0),
  PRIMARY KEY (order_id, product_id)
);
-- Setara MySQL: PK BIGINT AUTO_INCREMENT, sintaks REFERENCES sama (hanya InnoDB)
```

- Selalu deklarasikan FK di DB (bukan hanya di ORM); index kolom FK (PG **tidak** meng-index FK otomatis — FK tanpa index menyebabkan full scan/lock saat parent di-DELETE/UPDATE; MySQL/InnoDB meng-index-nya).
- Tulis `ON DELETE` secara eksplisit setiap kali, bahkan saat itu default (`NO ACTION`/`RESTRICT` = default paling aman; `CASCADE` hemat — hanya untuk anak yang dimiliki penuh seperti `order_items`; `SET NULL` hanya bila disengaja). Di SQL tulisan tangan nyata, 47,5% FK tidak mendeklarasikan `ON DELETE` — itu bau saat review. Sumber: https://blog.mcdview.dev/en/naming-and-typing-conventions-of-real-database-schemas/
- Tipe FK harus sama persis dengan tipe PK yang dirujuk (`bigint → bigint`, `uuid → uuid`).

## 4. Constraint

| Constraint | Tujuan | Contoh |
|---|---|---|
| `PRIMARY KEY` | Identifier unik + NOT NULL; otomatis membuat unique B-tree index; maksimal satu per tabel | `id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY` |
| `FOREIGN KEY` | Integritas referensial | Lihat §3 |
| `UNIQUE` | Tanpa duplikat (PG: opsi `NULLS NOT DISTINCT`; beberapa NULL diizinkan secara default) | `email TEXT NOT NULL UNIQUE` |
| `CHECK` | Aturan per baris; PG: harus immutable, tidak bisa merujuk baris/tabel lain (pakai trigger/EXCLUDE/FK untuk aturan lintas baris) | `price NUMERIC CHECK (price > 0)`, `CHECK (price > discounted_price)` |
| `NOT NULL` | Kolom wajib punya nilai; dokumen PG: "in most database designs the majority of columns should be marked not null" | `name TEXT NOT NULL` |
| `DEFAULT` | Nilai saat dihilangkan | `created_at TIMESTAMPTZ NOT NULL DEFAULT now()`, `is_active BOOLEAN NOT NULL DEFAULT true` |
| `EXCLUDE` (khusus PG) | Tanpa range yang tumpang tindih (mis. booking) | `EXCLUDE USING gist (room_id WITH =, during WITH &&)` |

Sumber resmi (dibuka 2026-11-29): https://www.postgresql.org/docs/current/ddl-constraints.html — CHECK (`price > 0`), NOT NULL, UNIQUE (auto B-tree index; partial unique index untuk "hanya sebagian baris"), PK (unik + NOT NULL, auto B-tree index; "Relational database theory dictates that every table must have a primary key… usually best to follow it"), FK bagian 5.5.1–5.5.5.

## 5. Naming convention (aturan skill — pilih satu, tegakkan)

Konsensus (dengan satu perbedaan pendapat yang perlu dicatat): **lowercase `snake_case` di mana-mana** (PG melipat identifier tanpa quote ke lowercase; case nama tabel MySQL bergantung OS/`lower_case_table_names` — `snake_case` selamat di semua engine). Kata penuh, tanpa singkatan kecuali ada di daftar yang disetujui; tanpa reserved word (`user` → `app_user`, `order` → `sales_order`); ≤63 karakter (batas PG).

| Objek | Konvensi | Contoh |
|---|---|---|
| Tabel | Kata benda singular, lowercase snake_case — *atau* plural, tapi pilih satu dan jangan pernah campur | `order_item` (singular, DbSchema/Dev.to) — catatan: plural `users/orders` juga umum (76–82% skema nyata snake_case; plural mayoritas di korpus 6.004 skema — keduanya boleh bila konsisten) |
| Kolom | lowercase snake_case | `unit_price`, `created_at` |
| Kolom PK | `id` | `id` (76,4% PK kolom tunggal di skema nyata) |
| Kolom FK | `<tabel yang dirujuk, singular>_id` (nama peran bila satu tabel menunjuk dua kali: `author_id` / `reviewer_id`) | `customer_id → customers.id` |
| Constraint PK | `pk_<tabel>` | `pk_sales_order` |
| Constraint FK | `fk_<tabel>_<yang dirujuk>` | `fk_sales_order_customer` |
| Constraint/index unik | `uq_<tabel>_<kolom>` / `idx_<tabel>_<kolom>` | `uq_users_email`, `idx_orders_customer_date` |
| Junction table | `<tabel1>_<tabel2>` (alfabetis atau urutan domain) | `order_items`, `student_courses` |

Sumber: https://dev.to/sqemo/database-naming-conventions-a-practical-guide-for-tables-and-columns-45pm · https://dbschema.com/blog/design/database-naming-conventions/ · https://blog.mcdview.dev/en/naming-and-typing-conventions-of-real-database-schemas/ (empiris: 81,7% tabel snake_case, 76,4% PK bernama `id`, FK `<tabel>_id` 58,6%)

**Keputusan repo ini:** tabel plural (`users`, `orders`, `order_items`, `products`, `categories`) — konsisten di semua contoh. Nama tabel `user` dan `order` (singular) tidak pernah dipakai karena reserved word.
