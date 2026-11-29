-- ============================================================================
-- Example online store schema — MySQL 8.4 (InnoDB, utf8mb4)
-- File: examples/ecommerce-mysql.sql
--
-- Same tables as examples/ecommerce-postgresql.sql:
-- users, categories, products, orders, order_items (junction),
-- product_categories (junction), reviews.
-- Main differences vs PostgreSQL:
--   * BIGINT AUTO_INCREMENT (not IDENTITY); no sequence.
--   * TIMESTAMP (limit 19 Jan 2038 — use DATETIME for dates after that).
--   * DECIMAL(19,4) for money; JSON (not JSONB).
--   * Built-in FULLTEXT index (not tsvector + GIN).
--   * MySQL has NO partial index — a unique email that ignores deleted rows
--     is implemented via a generated column (see users.email_live).
-- Note: this example has NOT been run against a live database — test it
-- on MySQL 8.4 before using it in production (see README.md).
-- ============================================================================

CREATE TABLE users (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  -- Public ID (UUIDv7) filled in by the app; store as CHAR(36).
  -- Do not use the internal id in URLs/APIs.
  public_id CHAR(36) NOT NULL UNIQUE,
  email VARCHAR(255) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  full_name VARCHAR(255) NOT NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  deleted_at TIMESTAMP NULL DEFAULT NULL,
  -- Workaround for partial unique index (MySQL has none):
  -- email_live holds the email only while the row is still live, NULL when deleted.
  -- UNIQUE on this column allows many NULLs, so a deleted row's email
  -- can be reused, while a live row's email stays unique.
  email_live VARCHAR(255) GENERATED ALWAYS AS (IF(deleted_at IS NULL, email, NULL)) STORED,
  UNIQUE KEY uq_users_email_live (email_live)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE categories (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  slug VARCHAR(255) NOT NULL UNIQUE,
  -- Category hierarchy: NULL = root category.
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
  -- Schemaless attributes (color, size, etc.). If a field is routinely
  -- filtered on, promote it to a real column or a functional index.
  attributes JSON NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  deleted_at TIMESTAMP NULL DEFAULT NULL,
  INDEX idx_products_price (price),
  INDEX idx_products_active_created (is_active, created_at),
  -- Full-text search MySQL (MATCH ... AGAINST). Note: words <3 characters
  -- are ignored by default (innodb_ft_min_token_size), there is a stopword list,
  -- no stemming, and the 50% rule in natural-language mode.
  FULLTEXT KEY ft_products_search (name, description)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- Junction table N:N products <-> categories, designed as an entity:
-- it has extra columns (is_primary, sort_order), not a plain @ManyToMany.
CREATE TABLE product_categories (
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
  category_id BIGINT NOT NULL REFERENCES categories (id) ON DELETE RESTRICT,
  is_primary TINYINT(1) NOT NULL DEFAULT 0,
  sort_order INT NOT NULL DEFAULT 0,
  PRIMARY KEY (product_id, category_id),
  -- InnoDB indexes FKs automatically, but an explicit index on the second FK
  -- is still written so the intent is clear.
  INDEX idx_product_categories_category (category_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE orders (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  public_id CHAR(36) NOT NULL UNIQUE,
  user_id BIGINT NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
  status VARCHAR(20) NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'paid', 'shipped', 'delivered', 'cancelled')),
  -- Order total stored as a fact at checkout (prices can change
  -- in products; this is not redundancy — these are two different facts).
  total DECIMAL(19,4) NOT NULL DEFAULT 0 CHECK (total >= 0),
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  deleted_at TIMESTAMP NULL DEFAULT NULL,
  -- Composite index: equality column (user_id) first, range/sort last.
  INDEX idx_orders_user_created (user_id, created_at),
  INDEX idx_orders_status (status)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

CREATE TABLE order_items (
  order_id BIGINT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
  product_id BIGINT NOT NULL REFERENCES products (id) ON DELETE RESTRICT,
  quantity INT NOT NULL CHECK (quantity > 0),
  -- Unit price at purchase time (not the current products price).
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
  -- One user may write only one review per product.
  UNIQUE KEY uq_reviews_user_product (user_id, product_id),
  INDEX idx_reviews_product_created (product_id, created_at)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- ============================================================================
-- Example queries + EXPLAIN ANALYZE (run after there is data).
-- MySQL: EXPLAIN / EXPLAIN ANALYZE (8.0.18+); EXPLAIN FORMAT=JSON for details.
-- ============================================================================

-- Latest orders of one user (using idx_orders_user_created):
-- SELECT id, status, total, created_at FROM orders
--   WHERE user_id = 42 ORDER BY created_at DESC LIMIT 20;
-- EXPLAIN ANALYZE
--   SELECT id, status, total, created_at FROM orders
--   WHERE user_id = 42 ORDER BY created_at DESC LIMIT 20;

-- Contents of one order with product names (join order_items -> products):
-- SELECT p.name, oi.quantity, oi.unit_price
--   FROM order_items oi
--   JOIN products p ON p.id = oi.product_id
--   WHERE oi.order_id = 123;

-- Full-text search (using ft_products_search):
-- SELECT id, name FROM products
--   WHERE MATCH (name, description) AGAINST ('sepatu lari' IN BOOLEAN MODE)
--   LIMIT 20;

-- Products per category (using product_categories):
-- SELECT p.id, p.name, p.price FROM products p
--   JOIN product_categories pc ON pc.product_id = p.id
--   WHERE pc.category_id = 7 AND p.deleted_at IS NULL
--   ORDER BY p.created_at DESC LIMIT 20;
