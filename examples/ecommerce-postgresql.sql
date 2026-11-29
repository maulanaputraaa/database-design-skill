-- ============================================================================
-- Example online store schema — PostgreSQL 17–19
-- File: examples/ecommerce-postgresql.sql
--
-- Tables: users, categories, products, orders, order_items (junction),
--        product_categories (junction), reviews.
-- Conventions: PK BIGINT GENERATED ALWAYS AS IDENTITY (internal), money
-- NUMERIC(19,4), timestamp TIMESTAMPTZ DEFAULT now(), soft delete via
-- deleted_at + partial unique index.
-- Note: this example has NOT been run against a live database — test it
-- on PostgreSQL 18/19 before using it in production (see README.md).
-- ============================================================================

CREATE TABLE users (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  -- Public ID (UUIDv7) filled in by the app; do not use the internal id in URLs/APIs.
  public_id UUID NOT NULL UNIQUE,
  email TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  full_name TEXT NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

-- Partial unique index: email unique only among rows not yet
-- soft-deleted, so a deleted row's email can be reused.
CREATE UNIQUE INDEX uq_users_email_live ON users (lower(email)) WHERE deleted_at IS NULL;

CREATE TABLE categories (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  -- Category hierarchy: NULL = root category.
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
  -- Schemaless attributes (color, size, etc.). If a field is routinely
  -- filtered on, promote it to a real column or a GIN index (see below).
  attributes JSONB,
  -- Full-text column maintained by the DB from name + description.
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

-- Junction table N:N products <-> categories, designed as an entity:
-- it has extra columns (is_primary, sort_order), not a plain @ManyToMany.
CREATE TABLE product_categories (
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
  category_id BIGINT NOT NULL REFERENCES categories (id) ON DELETE RESTRICT,
  is_primary BOOLEAN NOT NULL DEFAULT false,
  sort_order INT NOT NULL DEFAULT 0,
  PRIMARY KEY (product_id, category_id)
);

-- Index on the second FK (PostgreSQL does not index FKs automatically).
CREATE INDEX idx_product_categories_category ON product_categories (category_id);

CREATE TABLE orders (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  public_id UUID NOT NULL UNIQUE,
  user_id BIGINT NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'paid', 'shipped', 'delivered', 'cancelled')),
  -- Order total stored as a fact at checkout (prices can change
  -- in products; this is not redundancy — these are two different facts).
  total NUMERIC(19,4) NOT NULL DEFAULT 0 CHECK (total >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at TIMESTAMPTZ
);

-- Composite index: equality column (user_id) first, range/sort last.
CREATE INDEX idx_orders_user_created ON orders (user_id, created_at DESC);
CREATE INDEX idx_orders_pending ON orders (created_at) WHERE status = 'pending';

CREATE TABLE order_items (
  order_id BIGINT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE RESTRICT,
  quantity INT NOT NULL CHECK (quantity > 0),
  -- Unit price at purchase time (not the current products price).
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
  -- One user may write only one review per product (that is still live).
  CONSTRAINT uq_reviews_user_product UNIQUE (user_id, product_id)
);

CREATE INDEX idx_reviews_product_created ON reviews (product_id, created_at DESC);

-- ============================================================================
-- Example queries + EXPLAIN ANALYZE (run after there is data; read output
-- from bottom to top — red flag: Seq Scan on a large table, Sort without an index,
-- estimates far off from actuals).
-- ============================================================================

-- Latest orders of one user (using idx_orders_user_created):
-- SELECT id, status, total, created_at FROM orders
--   WHERE user_id = 42 ORDER BY created_at DESC LIMIT 20;
-- EXPLAIN (ANALYZE, BUFFERS)
--   SELECT id, status, total, created_at FROM orders
--   WHERE user_id = 42 ORDER BY created_at DESC LIMIT 20;

-- Contents of one order with product names (join order_items -> products):
-- SELECT p.name, oi.quantity, oi.unit_price
--   FROM order_items oi
--   JOIN products p ON p.id = oi.product_id
--   WHERE oi.order_id = 123;
-- EXPLAIN ANALYZE
--   SELECT p.name, oi.quantity, oi.unit_price
--   FROM order_items oi
--   JOIN products p ON p.id = oi.product_id
--   WHERE oi.order_id = 123;

-- Full-text search (using idx_products_search, GIN):
-- SELECT id, name FROM products
--   WHERE search_vector @@ plainto_tsquery('english', 'sepatu lari')
--   ORDER BY ts_rank(search_vector, plainto_tsquery('english', 'sepatu lari')) DESC
--   LIMIT 20;

-- Products per category (using product_categories):
-- SELECT p.id, p.name, p.price FROM products p
--   JOIN product_categories pc ON pc.product_id = p.id
--   WHERE pc.category_id = 7 AND p.deleted_at IS NULL
--   ORDER BY p.created_at DESC LIMIT 20;

-- Create an index in production without a write lock:
-- CREATE INDEX CONCURRENTLY idx_orders_status ON orders (status);
