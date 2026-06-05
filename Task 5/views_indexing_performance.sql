-- TASK 5: VIEWS, INDEXING & PERFORMANCE

-- Q1. seller_dashboard_view

CREATE OR REPLACE VIEW seller_dashboard_view AS
SELECT
    sp.seller_id,
    sp.business_name,
    COUNT(DISTINCT o.order_id) AS total_orders,
    SUM(oi.quantity * oi.unit_price) AS total_revenue,
    AVG(r.rating) AS average_rating
FROM seller_profiles sp
LEFT JOIN products p
    ON sp.seller_id = p.seller_id
LEFT JOIN order_items oi
    ON p.product_id = oi.product_id
LEFT JOIN orders o
    ON oi.order_id = o.order_id
LEFT JOIN reviews r
    ON p.product_id = r.product_id
GROUP BY sp.seller_id, sp.business_name;

-- Q2. monthly_revenue_view

CREATE OR REPLACE VIEW monthly_revenue_view AS
SELECT
    p.seller_id,
    DATE_TRUNC('month', o.created_at) AS revenue_month,
    SUM(oi.quantity * oi.unit_price) AS monthly_revenue
FROM orders o
JOIN order_items oi
    ON o.order_id = oi.order_id
JOIN products p
    ON oi.product_id = p.product_id
GROUP BY
    p.seller_id,
    DATE_TRUNC('month', o.created_at);

-- Q3. low_stock_view

CREATE OR REPLACE VIEW low_stock_view AS
SELECT
    i.inventory_id,
    p.product_name,
    w.warehouse_name,
    i.quantity_available
FROM inventory i
JOIN products p
    ON i.product_id = p.product_id
JOIN warehouses w
    ON i.warehouse_id = w.warehouse_id
WHERE i.quantity_available < 10;

-- Q4. customer_order_history_view

CREATE OR REPLACE VIEW customer_order_history_view AS
SELECT
    u.user_id,
    u.full_name,
    o.order_id,
    o.order_status,
    p.payment_status
FROM users u
JOIN orders o
    ON u.user_id = o.customer_id
LEFT JOIN payments p
    ON o.order_id = p.order_id;

-- Q5. abandoned_cart_view

CREATE OR REPLACE VIEW abandoned_cart_view AS
SELECT
    c.cart_id,
    u.email,
    COUNT(ci.cart_item_id) AS item_count,
    SUM(ci.quantity * p.base_price) AS total_cart_value
FROM cart c
JOIN users u
    ON c.customer_id = u.user_id
JOIN cart_items ci
    ON c.cart_id = ci.cart_id
JOIN products p
    ON ci.product_id = p.product_id
WHERE c.created_at < CURRENT_TIMESTAMP - INTERVAL '24 HOURS'
GROUP BY
    c.cart_id,
    u.email;

-- Q6. B-Tree indexes on foreign keys

CREATE INDEX idx_orders_customer_id
ON orders(customer_id);

CREATE INDEX idx_order_items_order_id
ON order_items(order_id);

CREATE INDEX idx_order_items_product_id
ON order_items(product_id);

CREATE INDEX idx_payments_order_id
ON payments(order_id);

CREATE INDEX idx_inventory_product_id
ON inventory(product_id);

CREATE INDEX idx_inventory_warehouse_id
ON inventory(warehouse_id);

-- Q7. Composite index for seller dashboard queries

CREATE INDEX idx_orders_seller_created
ON orders(seller_id, created_at DESC);

-- Q8. Covering index on order_items

CREATE INDEX idx_order_items_covering
ON order_items(order_id)
INCLUDE(product_id, quantity, unit_price);

-- Q9. EXPLAIN ANALYZE before indexing

EXPLAIN ANALYZE
SELECT
    sp.seller_id,
    sp.business_name,
    SUM(oi.quantity * oi.unit_price) AS revenue
FROM seller_profiles sp
JOIN products p
    ON sp.seller_id = p.seller_id
JOIN order_items oi
    ON p.product_id = oi.product_id
GROUP BY
    sp.seller_id,
    sp.business_name;

-- Q10. Range partitioning on orders table

CREATE TABLE orders_partitioned (
    LIKE orders INCLUDING ALL
)
PARTITION BY RANGE(created_at);

CREATE TABLE orders_2025
PARTITION OF orders_partitioned
FOR VALUES FROM ('2025-01-01')
TO ('2026-01-01');

CREATE TABLE orders_2026
PARTITION OF orders_partitioned
FOR VALUES FROM ('2026-01-01')
TO ('2027-01-01');

EXPLAIN ANALYZE
SELECT *
FROM orders_partitioned
WHERE created_at >= '2026-01-01'
AND created_at < '2027-01-01';