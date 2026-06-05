--JOINS, SUBQUERIES & CTEs

-- Q1. List all products with seller name, brand name and category

SELECT
    p.product_id,
    p.product_name,
    sp.business_name AS seller_name,
    b.brand_name,
    c.category_name
FROM products p
JOIN seller_profiles sp ON p.seller_id = sp.seller_id
JOIN brands b ON p.brand_id = b.brand_id
JOIN product_categories pc ON p.product_id = pc.product_id
JOIN categories c ON pc.category_id = c.category_id;

-- Q2. Find all customers who have never placed an order

SELECT
    u.user_id,
    u.full_name,
    u.email
FROM users u
LEFT JOIN orders o
    ON u.user_id = o.customer_id
WHERE u.role = 'customer'
AND o.order_id IS NULL;

-- Q3. List all sellers along with their total number of products

SELECT
    sp.seller_id,
    sp.business_name,
    COUNT(p.product_id) AS total_products
FROM seller_profiles sp
LEFT JOIN products p
    ON sp.seller_id = p.seller_id
GROUP BY sp.seller_id, sp.business_name;

-- Q4. Retrieve each order with customer name, seller name, and total amount

SELECT DISTINCT
    o.order_id,
    u.full_name AS customer_name,
    sp.business_name AS seller_name,
    o.total_amount
FROM orders o
JOIN users u ON o.customer_id = u.user_id
JOIN order_items oi ON o.order_id = oi.order_id
JOIN products p ON oi.product_id = p.product_id
JOIN seller_profiles sp ON p.seller_id = sp.seller_id;

-- Q5. Find all products that have been ordered at least once

SELECT *
FROM products p
WHERE EXISTS (
    SELECT 1
    FROM order_items oi
    WHERE oi.product_id = p.product_id
);

-- Q6. Find all products that have never been ordered

SELECT *
FROM products p
WHERE NOT EXISTS (
    SELECT 1
    FROM order_items oi
    WHERE oi.product_id = p.product_id
);

-- Q7. List products priced above their category average

SELECT
    p.product_id,
    p.product_name,
    p.base_price
FROM products p
JOIN product_categories pc
    ON p.product_id = pc.product_id
WHERE p.base_price >
(
    SELECT AVG(p2.base_price)
    FROM products p2
    JOIN product_categories pc2
        ON p2.product_id = pc2.product_id
    WHERE pc2.category_id = pc.category_id
);

-- Q8. List the top 3 most expensive products per seller

SELECT *
FROM (
    SELECT
        p.*,
        ROW_NUMBER() OVER (
            PARTITION BY seller_id
            ORDER BY base_price DESC
        ) AS rn
    FROM products p
) ranked_products
WHERE rn <= 3;

-- Q9. Find customers who placed orders in every month of the last 6 months

SELECT
    customer_id
FROM orders
GROUP BY customer_id
HAVING COUNT(DISTINCT DATE_TRUNC('month', created_at)) = 6;

-- Q10. List all coupons that have never been used

SELECT
    c.*
FROM coupons c
LEFT JOIN coupon_usage cu
    ON c.coupon_id = cu.coupon_id
WHERE cu.coupon_id IS NULL;

-- Q11. Retrieve each seller's best-selling product

WITH product_sales AS (
    SELECT
        p.seller_id,
        p.product_id,
        p.product_name,
        SUM(oi.quantity) AS total_sold
    FROM products p
    JOIN order_items oi
        ON p.product_id = oi.product_id
    GROUP BY p.seller_id, p.product_id, p.product_name
)
SELECT *
FROM (
    SELECT *,
           RANK() OVER (
               PARTITION BY seller_id
               ORDER BY total_sold DESC
           ) AS rnk
    FROM product_sales
) ranked_sales
WHERE rnk = 1;

-- Q12. Find orders where the payment failed

SELECT
    o.order_id,
    p.payment_id,
    pt.transaction_status
FROM orders o
JOIN payments p
    ON o.order_id = p.order_id
JOIN payment_transactions pt
    ON p.payment_id = pt.payment_id
WHERE LOWER(pt.transaction_status) = 'failed';

-- Q13. List all products with average rating and review count

SELECT
    p.product_id,
    p.product_name,
    AVG(r.rating) AS average_rating,
    COUNT(r.review_id) AS review_count
FROM products p
LEFT JOIN reviews r
    ON p.product_id = r.product_id
GROUP BY p.product_id, p.product_name;

-- Q14. Sellers earning above overall average revenue

WITH seller_revenue AS (
    SELECT
        p.seller_id,
        SUM(oi.quantity * oi.unit_price) AS revenue
    FROM order_items oi
    JOIN products p
        ON oi.product_id = p.product_id
    GROUP BY p.seller_id
)
SELECT *
FROM seller_revenue
WHERE revenue >
(
    SELECT AVG(revenue)
    FROM seller_revenue
);

-- Q15. Find repeat customers with more than 5 completed orders

WITH repeat_customers AS (
    SELECT
        customer_id,
        COUNT(*) AS completed_orders
    FROM orders
    WHERE order_status = 'delivered'
    GROUP BY customer_id
)
SELECT *
FROM repeat_customers
WHERE completed_orders > 5;

-- Q16. Display full category hierarchy using recursive CTE

WITH RECURSIVE category_tree AS (
    SELECT
        category_id,
        category_name,
        parent_category_id,
        category_name::TEXT AS hierarchy_path
    FROM categories
    WHERE parent_category_id IS NULL

    UNION ALL

    SELECT
        c.category_id,
        c.category_name,
        c.parent_category_id,
        ct.hierarchy_path || ' > ' || c.category_name
    FROM categories c
    JOIN category_tree ct
        ON c.parent_category_id = ct.category_id
)
SELECT *
FROM category_tree;

-- Q17. List returned orders with customer, product, reason and refund amount

SELECT
    o.order_id,
    u.full_name,
    p.product_name,
    r.reason_code,
    rf.refund_amount
FROM returns r
JOIN refunds rf
    ON r.return_id = rf.return_id
JOIN order_items oi
    ON r.order_item_id = oi.order_item_id
JOIN products p
    ON oi.product_id = p.product_id
JOIN orders o
    ON oi.order_id = o.order_id
JOIN users u
    ON o.customer_id = u.user_id;

-- Q18. Find sellers who received at least one 1-star review

SELECT DISTINCT
    sp.seller_id,
    sp.business_name
FROM seller_profiles sp
JOIN products p
    ON sp.seller_id = p.seller_id
JOIN reviews r
    ON p.product_id = r.product_id
WHERE r.rating = 1;

-- Q19. Rank sellers by unique customers served and display top 10

WITH seller_customers AS (
    SELECT
        p.seller_id,
        COUNT(DISTINCT o.customer_id) AS unique_customers
    FROM orders o
    JOIN order_items oi
        ON o.order_id = oi.order_id
    JOIN products p
        ON oi.product_id = p.product_id
    GROUP BY p.seller_id
)
SELECT *
FROM seller_customers
ORDER BY unique_customers DESC
LIMIT 10;

-- Q20. List cart items never converted to an order

SELECT
    ci.cart_item_id,
    u.email,
    CURRENT_DATE - c.created_at::DATE AS cart_age_days
FROM cart_items ci
JOIN cart c
    ON ci.cart_id = c.cart_id
JOIN customer_profiles cp
    ON c.customer_id = cp.customer_id
JOIN users u
    ON cp.user_id = u.user_id
LEFT JOIN order_items oi
    ON ci.product_id = oi.product_id
WHERE oi.order_item_id IS NULL;