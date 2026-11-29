-- ============================================================================
-- Contoh skema toko online — MySQL 8.4 (InnoDB, utf8mb4)
-- File: examples/ecommerce-mysql.sql
--
-- Tabel yang sama seperti examples/ecommerce-postgresql.sql:
-- users, categories, products, orders, order_items (junction),
-- product_categories (junction), reviews.
-- Perbedaan utama vs PostgreSQL:
--   * BIGINT AUTO_INCREMENT (bukan IDENTITY); tanpa sequence.
--   * TIMESTAMP (batas 19 Jan 2038 — pakai DATETIME untuk tanggal setelah itu).
--   * DECIMAL(19,4) untuk uang; JSON (bukan JSONB).
--   * FULLTEXT index bawaan (bukan tsvector + GIN).
--   * MySQL TIDAK punya partial index — unique email yang mengabaikan baris
--     terhapus diwujudkan lewat generated column (lihat users.email_live).
-- Perhatian: contoh ini BELUM dijalankan di database live — uji dulu di
-- MySQL 8.4 sebelum dipakai produksi (lihat README.md).
-- ============================================================================

CREATE TABLE users (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  -- ID publik (UUIDv7) diisi aplikasi; simpan sebagai CHAR(36).
  -- Jangan pakai id internal di URL/API.
  public_id CHAR(36) NOT NULL UNIQUE,
  email VARCHAR(255) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  full_name VARCHAR(255) NOT NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  deleted_at TIMESTAMP NULL DEFAULT NULL,
  -- Workaround partial unique index (MySQL tidak punya):
  -- email_live hanya berisi email bila baris masih hidup, NULL bila terhapus.
  -- UNIQUE pada kolom ini mengizinkan banyak NULL, jadi email baris terhapus
  -- bisa dipakai lagi, sementara email baris hidup tetap unik.
  email_live VARCHAR(255) GENERATED ALWAYS AS (IF(deleted_at IS NULL, email, NULL)) STORED,
  UNIQUE KEY uq_users_email_live (email_live)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE categories (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  slug VARCHAR(255) NOT NULL UNIQUE,
  -- Hierarki kategori: NULL = kategori root.
  parent_id BIGINT NULL REFERENCES categories (id) ON DELETE SET NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_categories_parent (parent_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE products (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  public_id CHAR(36) NOT NULL UNIQUE,
  name VARCHAR(255) NOT NULL,
  slug VARCHAR(255) NOT NULL UNIQUE,
  description TEXT,
  price DECIMAL(19,4) NOT NULL CHECK (price > 0),
  stock INT NOT NULL DEFAULT 0 CHECK (stock >= 0),
  -- Atribut schemaless (warna, ukuran, dsb). Bila sebuah field rutin
  -- di-filter, naikkan jadi kolom nyata atau index fungsional.
  attributes JSON NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  deleted_at TIMESTAMP NULL DEFAULT NULL,
  INDEX idx_products_price (price),
  INDEX idx_products_active_created (is_active, created_at),
  -- Full-text search MySQL (MATCH ... AGAINST). Catatan: kata <3 karakter
  -- diabaikan secara default (innodb_ft_min_token_size), ada stopword list,
  -- tanpa stemming, dan aturan 50% di natural-language mode.
  FULLTEXT KEY ft_products_search (name, description)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- Junction table N:N produk <-> kategori, dirancang sebagai entitas:
-- ada kolom tambahan (is_primary, sort_order), bukan @ManyToMany polos.
CREATE TABLE product_categories (
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
  category_id BIGINT NOT NULL REFERENCES categories (id) ON DELETE RESTRICT,
  is_primary TINYINT(1) NOT NULL DEFAULT 0,
  sort_order INT NOT NULL DEFAULT 0,
  PRIMARY KEY (product_id, category_id),
  -- InnoDB meng-index FK otomatis, tapi index eksplisit pada FK kedua
  -- tetap ditulis supaya niatnya jelas.
  INDEX idx_product_categories_category (category_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE orders (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  public_id CHAR(36) NOT NULL UNIQUE,
  user_id BIGINT NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  status VARCHAR(20) NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'paid', 'shipped', 'delivered', 'cancelled')),
  -- Total order disimpan sebagai fakta saat checkout (harga bisa berubah
  -- di products; ini bukan redundansi — ini dua fakta berbeda).
  total DECIMAL(19,4) NOT NULL DEFAULT 0 CHECK (total >= 0),
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  deleted_at TIMESTAMP NULL DEFAULT NULL,
  -- Composite index: kolom equality (user_id) dulu, range/sort terakhir.
  INDEX idx_orders_user_created (user_id, created_at),
  INDEX idx_orders_status (status)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE order_items (
  order_id BIGINT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE RESTRICT,
  quantity INT NOT NULL CHECK (quantity > 0),
  -- Harga satuan saat pembelian (bukan harga products saat ini).
  unit_price DECIMAL(19,4) NOT NULL CHECK (unit_price >= 0),
  PRIMARY KEY (order_id, product_id),
  INDEX idx_order_items_product (product_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE reviews (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
  rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  body TEXT,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  deleted_at TIMESTAMP NULL DEFAULT NULL,
  -- Satu user hanya boleh menulis satu review per produk.
  UNIQUE KEY uq_reviews_user_product (user_id, product_id),
  INDEX idx_reviews_product_created (product_id, created_at)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- ============================================================================
-- Contoh query + EXPLAIN ANALYZE (jalankan setelah ada data).
-- MySQL: EXPLAIN / EXPLAIN ANALYZE (8.0.18+); EXPLAIN FORMAT=JSON untuk detail.
-- ============================================================================

-- Order terbaru milik satu user (memakai idx_orders_user_created):
-- SELECT id, status, total, created_at FROM orders
--   WHERE user_id = 42 ORDER BY created_at DESC LIMIT 20;
-- EXPLAIN ANALYZE
--   SELECT id, status, total, created_at FROM orders
--   WHERE user_id = 42 ORDER BY created_at DESC LIMIT 20;

-- Isi satu order dengan nama produk (join order_items -> products):
-- SELECT p.name, oi.quantity, oi.unit_price
--   FROM order_items oi
--   JOIN products p ON p.id = oi.product_id
--   WHERE oi.order_id = 123;

-- Pencarian full-text (memakai ft_products_search):
-- SELECT id, name FROM products
--   WHERE MATCH (name, description) AGAINST ('sepatu lari' IN BOOLEAN MODE)
--   LIMIT 20;

-- Produk per kategori (memakai product_categories):
-- SELECT p.id, p.name, p.price FROM products p
--   JOIN product_categories pc ON pc.product_id = p.id
--   WHERE pc.category_id = 7 AND p.deleted_at IS NULL
--   ORDER BY p.created_at DESC LIMIT 20;
