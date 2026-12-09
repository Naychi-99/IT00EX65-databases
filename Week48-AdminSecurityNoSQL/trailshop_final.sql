-- =====================================================================
-- TrailShop - Final database script (Week 48)
-- Target: PostgreSQL. Run with:  psql -U postgres -d trailshop -f trailshop_final.sql
-- Order: drop -> tables (dependency order) -> sample data -> views
--        -> indexes -> roles/privileges -> transactions
-- =====================================================================

-- ---------------------------------------------------------------------
-- 0. Clean slate (children first so the script can be re-run)
-- ---------------------------------------------------------------------
DROP VIEW  IF EXISTS v_product_ratings, v_order_totals, v_low_stock CASCADE;
DROP TABLE IF EXISTS review_votes, reviews, payments, order_items, orders,
                     product_categories, categories, customers, products CASCADE;

-- ---------------------------------------------------------------------
-- 1. Existing tables (parents first)
-- ---------------------------------------------------------------------
CREATE TABLE products (
    product_id     SERIAL PRIMARY KEY,
    name           VARCHAR(200)   NOT NULL,
    description    TEXT,
    price          NUMERIC(10,2)  NOT NULL CHECK (price >= 0),
    stock_quantity INTEGER        NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    created_at     TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE customers (
    customer_id SERIAL PRIMARY KEY,
    first_name  VARCHAR(100) NOT NULL,
    last_name   VARCHAR(100) NOT NULL,
    email       VARCHAR(255) NOT NULL UNIQUE,
    city        VARCHAR(100),
    created_at  TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE categories (
    category_id SERIAL PRIMARY KEY,
    name        VARCHAR(100) NOT NULL UNIQUE,
    description TEXT
);

-- Junction table: many-to-many between products and categories.
CREATE TABLE product_categories (
    product_id  INTEGER NOT NULL REFERENCES products(product_id)   ON DELETE CASCADE,
    category_id INTEGER NOT NULL REFERENCES categories(category_id) ON DELETE CASCADE,
    PRIMARY KEY (product_id, category_id)
);

CREATE TABLE orders (
    order_id    SERIAL PRIMARY KEY,
    -- RESTRICT: a customer with order history must not be deleted
    -- (financial records have to stay traceable).
    customer_id INTEGER     NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    order_date  TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status      VARCHAR(20) NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending', 'paid', 'shipped', 'delivered', 'cancelled'))
);

CREATE TABLE order_items (
    order_item_id SERIAL PRIMARY KEY,
    -- CASCADE: order lines have no meaning without their order.
    order_id      INTEGER       NOT NULL REFERENCES orders(order_id)     ON DELETE CASCADE,
    -- RESTRICT: a product that has been sold cannot disappear from history.
    product_id    INTEGER       NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    quantity      INTEGER       NOT NULL CHECK (quantity > 0),
    unit_price    NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),  -- price at time of sale
    UNIQUE (order_id, product_id)
);

CREATE TABLE payments (
    payment_id SERIAL PRIMARY KEY,
    order_id   INTEGER       NOT NULL REFERENCES orders(order_id) ON DELETE RESTRICT,
    amount     NUMERIC(10,2) NOT NULL CHECK (amount > 0),
    method     VARCHAR(20)   NOT NULL CHECK (method IN ('card', 'paypal', 'bank_transfer', 'mobilepay')),
    status     VARCHAR(20)   NOT NULL DEFAULT 'completed'
               CHECK (status IN ('pending', 'completed', 'failed', 'refunded')),
    paid_at    TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------
-- 2. NEW TABLES: product reviews
-- Business purpose: the seven existing tables record what was sold, but
-- not what customers think of it. `reviews` stores one rating and text
-- per customer per product, and `review_votes` stores which reviews other
-- customers found helpful, so TrailShop can show ratings and rank the most
-- useful reviews. Each is its own table because one product has many
-- reviews and one review has many votes (1:N relationships).
-- ---------------------------------------------------------------------
CREATE TABLE reviews (
    review_id   SERIAL PRIMARY KEY,
    -- CASCADE: reviews of a product are meaningless once the product is removed.
    product_id  INTEGER      NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
    -- SET NULL: if a customer account is removed, keep the review text and
    -- rating (they still inform other shoppers) but anonymise the author.
    customer_id INTEGER      REFERENCES customers(customer_id) ON DELETE SET NULL,
    rating      SMALLINT     NOT NULL CHECK (rating BETWEEN 1 AND 5),
    title       VARCHAR(200) NOT NULL,
    body        TEXT,
    created_at  TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (product_id, customer_id)   -- one review per customer per product
);

CREATE TABLE review_votes (
    -- CASCADE: a vote cannot exist without the review it is about.
    review_id   INTEGER   NOT NULL REFERENCES reviews(review_id)     ON DELETE CASCADE,
    -- CASCADE: if the voter's account is deleted, their vote goes with it.
    customer_id INTEGER   NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    is_helpful  BOOLEAN   NOT NULL,
    voted_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (review_id, customer_id)  -- one vote per customer per review
);

-- ---------------------------------------------------------------------
-- 3. Sample data (parents before children; >= 5 rows per table)
-- ---------------------------------------------------------------------
INSERT INTO categories (name, description) VALUES
('Footwear',   'Trail running shoes and hiking boots'),
('Backpacks',  'Daypacks and multi-day packs'),
('Clothing',   'Technical jackets, base layers and socks'),
('Camping',    'Tents, sleeping bags and stoves'),
('Accessories','Headlamps, poles and bottles'),
('Navigation', 'Maps, compasses and GPS devices');

INSERT INTO products (name, description, price, stock_quantity) VALUES
('Trail Runner Pro',     'Grippy trail running shoe',           129.90, 40),
('Summit Hiking Boots',  'Waterproof leather boots',            189.00, 25),
('Daypack 25L',          'Lightweight daypack',                  69.50, 60),
('Expedition Pack 65L',  'Multi-day backpack',                  219.00, 12),
('Storm Shell Jacket',   'Waterproof breathable jacket',        149.00, 30),
('Merino Base Layer',    'Merino wool long-sleeve',              79.90, 50),
('Aurora Headlamp',      '400 lumen rechargeable headlamp',      39.90, 80),
('Two-Person Tent',      '3-season lightweight tent',           299.00,  8),
('Carbon Trekking Poles','Foldable carbon poles',                89.00, 35),
('Pocket Compass',       'Liquid-filled baseplate compass',      19.90,  4),
('Insulated Bottle',     '750 ml steel bottle, keeps drinks hot', 24.90, 45);

INSERT INTO product_categories (product_id, category_id) VALUES
(1,1),(2,1),(3,2),(4,2),(5,3),(6,3),(7,5),(8,4),(9,5),(10,6),(4,4),(9,4),(11,5);

INSERT INTO customers (first_name, last_name, email, city) VALUES
('Anna',  'Virtanen', 'anna.virtanen@example.com', 'Helsinki'),
('Erik',  'Lehtinen', 'erik.lehtinen@example.com', 'Hyvinkää'),
('Maria', 'Korhonen', 'maria.korhonen@example.com','Tampere'),
('Juha',  'Mäkelä',   'juha.makela@example.com',   'Turku'),
('Liisa', 'Nieminen', 'liisa.nieminen@example.com','Espoo'),
('Mikko', 'Salo',     'mikko.salo@example.com',    'Oulu');

INSERT INTO orders (customer_id, order_date, status) VALUES
(1, '2026-09-03 10:15', 'delivered'),
(2, '2026-09-10 14:30', 'delivered'),
(3, '2026-09-21 09:05', 'delivered'),
(1, '2026-10-02 18:45', 'shipped'),
(4, '2026-10-12 11:20', 'paid'),
(5, '2026-11-05 16:10', 'pending'),
(2, '2026-11-18 08:55', 'cancelled');

INSERT INTO order_items (order_id, product_id, quantity, unit_price) VALUES
(1, 1, 1, 129.90),
(1, 7, 1,  39.90),
(2, 3, 1,  69.50),
(2, 9, 1,  89.00),
(3, 2, 1, 189.00),
(3, 6, 2,  79.90),
(4, 5, 1, 149.00),
(4, 10,2,  19.90),
(5, 4, 1, 219.00),
(5, 7, 2,  39.90),
(6, 8, 1, 299.00),
(7, 1, 1, 129.90);

INSERT INTO payments (order_id, amount, method, status, paid_at) VALUES
(1, 169.80, 'card',          'completed', '2026-09-03 10:17'),
(2, 158.50, 'paypal',        'completed', '2026-09-10 14:33'),
(3, 348.80, 'mobilepay',     'completed', '2026-09-21 09:07'),
(4, 188.80, 'card',          'completed', '2026-10-02 18:47'),
(5, 298.80, 'bank_transfer', 'completed', '2026-10-13 09:00'),
(6, 299.00, 'card',          'pending',   '2026-11-05 16:12'),
(7, 129.90, 'card',          'refunded',  '2026-11-18 09:00');

INSERT INTO reviews (product_id, customer_id, rating, title, body, created_at) VALUES
(1, 1, 5, 'Best trail shoes ever',  'Comfortable from day one, great grip on wet rocks.', '2026-09-20 12:00'),
(1, 2, 3, 'Good but runs narrow',   'Quality is fine but I needed a half size up.',       '2026-10-02 09:15'),
(3, 2, 4, 'Great daypack',          'Light and well ventilated.',                         '2026-09-25 17:40'),
(2, 3, 5, 'Perfect for Lapland',    'Dry feet after a full day of rain.',                 '2026-10-05 20:10'),
(6, 3, 4, 'Warm and soft',          'No itch, even after several days of wear.',          '2026-10-06 08:30'),
(7, 1, 5, 'Bright and light',       'Rechargeable battery lasts all night.',              '2026-09-22 21:05'),
(9, 2, 2, 'Locking mechanism slips','One pole collapsed on a steep descent.',             '2026-10-01 13:25'),
(5, 1, 4, 'Keeps the storm out',    'Slightly heavy, but very reliable.',                 '2026-10-20 10:00');

INSERT INTO review_votes (review_id, customer_id, is_helpful) VALUES
(1, 2, TRUE),
(1, 3, TRUE),
(1, 4, TRUE),
(2, 1, TRUE),
(2, 3, FALSE),
(4, 1, TRUE),
(4, 5, TRUE),
(7, 1, TRUE),
(7, 3, TRUE),
(8, 2, FALSE);

-- ---------------------------------------------------------------------
-- 4. Views
-- ---------------------------------------------------------------------
-- Order total per order (replaces a stored total, so it can never go stale).
CREATE VIEW v_order_totals AS
SELECT o.order_id,
       c.first_name || ' ' || c.last_name AS customer_name,
       o.order_date,
       o.status,
       SUM(oi.quantity * oi.unit_price)   AS order_total
FROM orders o
JOIN customers   c  ON c.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id   = o.order_id
GROUP BY o.order_id, c.first_name, c.last_name, o.order_date, o.status;

-- Average rating and review count per product (uses the new reviews table).
CREATE VIEW v_product_ratings AS
SELECT p.product_id,
       p.name,
       COUNT(r.review_id)           AS review_count,
       ROUND(AVG(r.rating), 2)      AS avg_rating
FROM products p
LEFT JOIN reviews r ON r.product_id = p.product_id
GROUP BY p.product_id, p.name;

-- Products that the warehouse should reorder.
CREATE VIEW v_low_stock AS
SELECT product_id, name, stock_quantity
FROM products
WHERE stock_quantity < 10;

-- ---------------------------------------------------------------------
-- 5. Indexes
-- ---------------------------------------------------------------------
-- Supports: "Show all orders for customer X" (customer order history page);
-- PostgreSQL does not index foreign key columns automatically.
CREATE INDEX idx_orders_customer_id ON orders (customer_id);

-- Supports: "Which orders contain product X?" and best-seller reports that
-- join order_items to products.
CREATE INDEX idx_order_items_product_id ON order_items (product_id);

-- Supports: "Show the reviews for product X, best rated first" (product page).
CREATE INDEX idx_reviews_product_rating ON reviews (product_id, rating DESC);

-- Supports: "Find the payment(s) for order X" and unpaid-order checks.
CREATE INDEX idx_payments_order_id ON payments (order_id);

-- ---------------------------------------------------------------------
-- 6. Roles and privileges (least privilege)
-- Roles are cluster-wide, so create them only if they do not exist yet.
-- ---------------------------------------------------------------------
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ts_analyst')   THEN CREATE ROLE ts_analyst   LOGIN PASSWORD 'analyst_pass';   END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ts_warehouse') THEN CREATE ROLE ts_warehouse LOGIN PASSWORD 'warehouse_pass'; END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ts_app')       THEN CREATE ROLE ts_app       LOGIN PASSWORD 'app_pass';       END IF;
END
$$;

-- Analyst: read-only everywhere (tables and views).
GRANT USAGE ON SCHEMA public TO ts_analyst;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO ts_analyst;

-- Warehouse: read everything, change only the stock column of products.
GRANT USAGE ON SCHEMA public TO ts_warehouse;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO ts_warehouse;
GRANT UPDATE (stock_quantity) ON products TO ts_warehouse;

-- Application: read/write on shop data and reviews, no DELETE, no payments.
GRANT USAGE ON SCHEMA public TO ts_app;
GRANT SELECT, INSERT, UPDATE ON products, orders, order_items, customers TO ts_app;
GRANT SELECT, INSERT, UPDATE ON reviews TO ts_app;
GRANT SELECT, INSERT, UPDATE ON review_votes TO ts_app;
GRANT SELECT ON categories, product_categories, v_product_ratings TO ts_app;
-- SERIAL columns need sequence access for INSERT to work.
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO ts_app;

-- Future tables created by the current user are readable by the analyst.
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO ts_analyst;

-- ---------------------------------------------------------------------
-- 7. Transactions
-- ---------------------------------------------------------------------
-- Transaction 1 (COMMIT): placing an order. The order, its line item, the
-- stock decrease and the payment succeed or fail together (atomicity), so
-- stock can never drop without an order, or an order exist without payment.
BEGIN;
    INSERT INTO orders (customer_id, status) VALUES (6, 'paid');

    INSERT INTO order_items (order_id, product_id, quantity, unit_price)
    VALUES (currval('orders_order_id_seq'), 7, 2, 39.90);

    UPDATE products
       SET stock_quantity = stock_quantity - 2
     WHERE product_id = 7;            -- CHECK (stock_quantity >= 0) guards overselling

    INSERT INTO payments (order_id, amount, method, status)
    VALUES (currval('orders_order_id_seq'), 79.80, 'mobilepay', 'completed');
COMMIT;

-- Transaction 2 (ROLLBACK): demonstrates undoing work. The price change is
-- visible inside the transaction, but ROLLBACK restores the original value.
BEGIN;
    UPDATE products SET price = price * 0.5 WHERE product_id = 8;
    SELECT product_id, name, price FROM products WHERE product_id = 8;  -- shows the halved price
ROLLBACK;
SELECT product_id, name, price FROM products WHERE product_id = 8;     -- original 299.00 again
