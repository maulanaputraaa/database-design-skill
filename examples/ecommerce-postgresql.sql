-- ============================================================================
-- Contoh skema toko online — PostgreSQL 17–19
-- File: examples/ecommerce-postgresql.sql
--
-- Tabel: users, categories, products, orders, order_items (junction),
--        product_categories (junction), reviews.
-- Konvensi: PK BIGINT GENERATED ALWAYS AS IDENTITY (internal), uang
-- NUMERIC(19,4), timestamp TIMESTAMPTZ DEFAULT now(), soft delete via
-- deleted_at + partial unique index.
-- Perhatian: contoh ini BELUM dijalankan di database live — uji dulu di
-- PostgreSQL 18/19 sebelum dipakai produksi (lihat README.md).
-- ============================================================================

CREATE TABLE users (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  -- ID publik (UUIDv7) diisi aplikasi; jangan pakai id internal di URL/API.
  public_id UUID NOT NULL UNIQUE,
  email TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

-- Partial unique index: email unik hanya di antara baris yang belum
-- di-soft-delete, supaya email baris terhapus bisa dipakai lagi.
CREATE UNIQUE INDEX uq_users_email_live ON users (lower(email)) WHERE deleted_at IS NULL;

CREATE TABLE categories (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  -- Hierarki kategori: NULL = kategori root.
  parent_id BIGINT REFERENCES categories (id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_categories_parent ON categories (parent_id);

CREATE TABLE products (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  public_id UUID NOT NULL UNIQUE,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  description TEXT,
  price NUMERIC(19,4) NOT NULL CHECK (price > 0),
  stock INT NOT NULL DEFAULT 0 CHECK (stock >= 0),
  -- Atribut schemaless (warna, ukuran, dsb). Bila sebuah field rutin
  -- di-filter, naikkan jadi kolom nyata atau index GIN (lihat bawah).
  attributes JSONB,
  -- Kolom full-text yang dirawat DB dari name + description.
  search_vector TSVECTOR GENERATED ALWAYS AS (
    to_tsvector('english', coalesce(name, '') || ' ' || coalesce(description, ''))
  ) STORED,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_products_search ON products USING GIN (search_vector);
CREATE INDEX idx_products_price ON products (price);
CREATE INDEX idx_products_active_created ON products (is_active, created_at DESC) WHERE deleted_at IS NULL;

-- Junction table N:N produk <-> kategori, dirancang sebagai entitas:
-- ada kolom tambahan (is_primary, sort_order), bukan @ManyToMany polos.
CREATE TABLE product_categories (
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
  category_id BIGINT NOT NULL REFERENCES categories (id) ON DELETE RESTRICT,
  is_primary BOOLEAN NOT NULL DEFAULT false,
  sort_order INT NOT NULL DEFAULT 0,
  PRIMARY KEY (product_id, category_id)
);

-- Index pada FK kedua (PostgreSQL tidak meng-index FK otomatis).
CREATE INDEX idx_product_categories_category ON product_categories (category_id);

CREATE TABLE orders (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  public_id UUID NOT NULL UNIQUE,
  user_id BIGINT NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'paid', 'shipped', 'delivered', 'cancelled')),
  -- Total order disimpan sebagai fakta saat checkout (harga bisa berubah
  -- di products; ini bukan redundansi — ini dua fakta berbeda).
  total NUMERIC(19,4) NOT NULL DEFAULT 0 CHECK (total >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

-- Composite index: kolom equality (user_id) dulu, range/sort terakhir.
CREATE INDEX idx_orders_user_created ON orders (user_id, created_at DESC);
CREATE INDEX idx_orders_pending ON orders (created_at) WHERE status = 'pending';

CREATE TABLE order_items (
  order_id BIGINT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE RESTRICT,
  quantity INT NOT NULL CHECK (quantity > 0),
  -- Harga satuan saat pembelian (bukan harga products saat ini).
  unit_price NUMERIC(19,4) NOT NULL CHECK (unit_price >= 0),
  PRIMARY KEY (order_id, product_id)
);

CREATE INDEX idx_order_items_product ON order_items (product_id);

CREATE TABLE reviews (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id BIGINT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
  rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  body TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ,
  -- Satu user hanya boleh menulis satu review per produk (yang masih hidup).
  CONSTRAINT uq_reviews_user_product UNIQUE (user_id, product_id)
);

CREATE INDEX idx_reviews_product_created ON reviews (product_id, created_at DESC);

-- ============================================================================
-- Contoh query + EXPLAIN ANALYZE (jalankan setelah ada data; baca output
-- dari bawah ke atas — red flag: Seq Scan di tabel besar, Sort tanpa index,
-- estimasi vs aktual yang jauh menyimpang).
-- ============================================================================

-- Order terbaru milik satu user (memakai idx_orders_user_created):
-- SELECT id, status, total, created_at FROM orders
--   WHERE user_id = 42 ORDER BY created_at DESC LIMIT 20;
-- EXPLAIN (ANALYZE, BUFFERS)
--   SELECT id, status, total, created_at FROM orders
--   WHERE user_id = 42 ORDER BY created_at DESC LIMIT 20;

-- Isi satu order dengan nama produk (join order_items -> products):
-- SELECT p.name, oi.quantity, oi.unit_price
--   FROM order_items oi
--   JOIN products p ON p.id = oi.product_id
--   WHERE oi.order_id = 123;
-- EXPLAIN ANALYZE
--   SELECT p.name, oi.quantity, oi.unit_price
--   FROM order_items oi
--   JOIN products p ON p.id = oi.product_id
--   WHERE oi.order_id = 123;

-- Pencarian full-text (memakai idx_products_search, GIN):
-- SELECT id, name FROM products
--   WHERE search_vector @@ plainto_tsquery('english', 'sepatu lari')
--   ORDER BY ts_rank(search_vector, plainto_tsquery('english', 'sepatu lari')) DESC
--   LIMIT 20;

-- Produk per kategori (memakai product_categories):
-- SELECT p.id, p.name, p.price FROM products p
--   JOIN product_categories pc ON pc.product_id = p.id
--   WHERE pc.category_id = 7 AND p.deleted_at IS NULL
--   ORDER BY p.created_at DESC LIMIT 20;

-- Buat index di produksi tanpa write lock:
-- CREATE INDEX CONCURRENTLY idx_orders_status ON orders (status);
