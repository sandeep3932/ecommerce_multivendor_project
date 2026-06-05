-- TASK 3: WINDOW FUNCTIONS & ANALYTICS

-- Q1. Rank all products by total revenue within each category

SELECT
    c.category_id,
    c.category_name,
    p.product_id,
    p.product_name,
    SUM(oi.quantity * oi.unit_price) AS revenue,
    RANK() OVER (
        PARTITION BY c.category_id
        ORDER BY SUM(oi.quantity * oi.unit_price) DESC
    ) AS revenue_rank
FROM products p
JOIN product_categories pc ON p.product_id = pc.product_id
JOIN categories c ON pc.category_id = c.category_id
JOIN order_items oi ON p.product_id = oi.product_id
GROUP BY c.category_id, c.category_name, p.product_id, p.product_name;

-- Q2. Top 5 best-selling products per category

SELECT *
FROM (
    SELECT
        c.category_name,
        p.product_name,
        SUM(oi.quantity) AS total_sold,
        RANK() OVER (
            PARTITION BY c.category_id
            ORDER BY SUM(oi.quantity) DESC
        ) AS rank_no
    FROM products p
    JOIN product_categories pc ON p.product_id = pc.product_id
    JOIN categories c ON pc.category_id = c.category_id
    JOIN order_items oi ON p.product_id = oi.product_id
    GROUP BY c.category_id, c.category_name, p.product_name
) ranked_products
WHERE rank_no <= 5;

-- Q3. Assign ROW_NUMBER to each customer's orders

SELECT
    customer_id,
    order_id,
    created_at,
    ROW_NUMBER() OVER (
        PARTITION BY customer_id
        ORDER BY created_at
    ) AS order_sequence
FROM orders;

-- Q4. Running total revenue per seller by month

SELECT
    seller_id,
    revenue_month,
    monthly_revenue,
    SUM(monthly_revenue) OVER (
        PARTITION BY seller_id
        ORDER BY revenue_month
    ) AS running_total
FROM (
    SELECT
        p.seller_id,
        DATE_TRUNC('month', o.created_at) AS revenue_month,
        SUM(oi.quantity * oi.unit_price) AS monthly_revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.seller_id, DATE_TRUNC('month', o.created_at)
) seller_revenue;

-- Q5. Month-over-month revenue change per seller

SELECT
    seller_id,
    revenue_month,
    monthly_revenue,
    monthly_revenue -
    LAG(monthly_revenue) OVER (
        PARTITION BY seller_id
        ORDER BY revenue_month
    ) AS revenue_change
FROM (
    SELECT
        p.seller_id,
        DATE_TRUNC('month', o.created_at) AS revenue_month,
        SUM(oi.quantity * oi.unit_price) AS monthly_revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.seller_id, DATE_TRUNC('month', o.created_at)
) revenue_data;

-- Q6. Month-over-month revenue growth percentage

SELECT
    seller_id,
    revenue_month,
    monthly_revenue,
    ROUND(
        (
            (monthly_revenue -
            LAG(monthly_revenue) OVER (
                PARTITION BY seller_id
                ORDER BY revenue_month
            ))
            /
            NULLIF(
                LAG(monthly_revenue) OVER (
                    PARTITION BY seller_id
                    ORDER BY revenue_month
                ),0
            )
        ) * 100,
        2
    ) AS growth_percentage
FROM (
    SELECT
        p.seller_id,
        DATE_TRUNC('month', o.created_at) AS revenue_month,
        SUM(oi.quantity * oi.unit_price) AS monthly_revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.seller_id, DATE_TRUNC('month', o.created_at)
) revenue_data;

-- Q7. Sellers whose revenue dropped from previous month

WITH monthly_revenue AS (
    SELECT
        p.seller_id,
        DATE_TRUNC('month', o.created_at) AS revenue_month,
        SUM(oi.quantity * oi.unit_price) AS monthly_revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.seller_id, DATE_TRUNC('month', o.created_at)
)
SELECT *
FROM (
    SELECT *,
           LAG(monthly_revenue) OVER (
               PARTITION BY seller_id
               ORDER BY revenue_month
           ) AS previous_month_revenue
    FROM monthly_revenue
) revenue_comparison
WHERE monthly_revenue < previous_month_revenue;

-- Q8. 7-day rolling average order value

SELECT
    order_id,
    created_at,
    total_amount,
    AVG(total_amount) OVER (
        ORDER BY created_at
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_average
FROM orders;

-- Q9. Rank customers by total lifetime spend

SELECT
    customer_id,
    SUM(total_amount) AS total_spent,
    DENSE_RANK() OVER (
        ORDER BY SUM(total_amount) DESC
    ) AS customer_rank
FROM orders
GROUP BY customer_id;

-- Q10. Divide products into revenue quartiles

SELECT
    product_id,
    product_name,
    revenue,
    NTILE(4) OVER (
        ORDER BY revenue DESC
    ) AS revenue_quartile
FROM (
    SELECT
        p.product_id,
        p.product_name,
        SUM(oi.quantity * oi.unit_price) AS revenue
    FROM products p
    JOIN order_items oi ON p.product_id = oi.product_id
    GROUP BY p.product_id, p.product_name
) product_revenue;

-- Q11. First and latest order date per customer

SELECT
    customer_id,
    order_id,
    MIN(created_at) OVER (
        PARTITION BY customer_id
    ) AS first_order_date,
    MAX(created_at) OVER (
        PARTITION BY customer_id
    ) AS latest_order_date
FROM orders;

-- Q12. Order item contribution percentage

SELECT
    order_id,
    product_id,
    quantity,
    unit_price,
    ROUND(
        (quantity * unit_price) * 100.0
        /
        SUM(quantity * unit_price)
        OVER (PARTITION BY order_id),
        2
    ) AS contribution_percentage
FROM order_items;

-- Q13. Days between consecutive customer orders

SELECT
    customer_id,
    order_id,
    created_at,
    LEAD(created_at) OVER (
        PARTITION BY customer_id
        ORDER BY created_at
    ) - created_at AS days_between_orders
FROM orders;

-- Q14. Best-selling month per seller

SELECT *
FROM (
    SELECT
        seller_id,
        revenue_month,
        monthly_revenue,
        RANK() OVER (
            PARTITION BY seller_id
            ORDER BY monthly_revenue DESC
        ) AS rank_no
    FROM (
        SELECT
            p.seller_id,
            DATE_TRUNC('month', o.created_at) AS revenue_month,
            SUM(oi.quantity * oi.unit_price) AS monthly_revenue
        FROM orders o
        JOIN order_items oi ON o.order_id = oi.order_id
        JOIN products p ON oi.product_id = p.product_id
        GROUP BY p.seller_id, DATE_TRUNC('month', o.created_at)
    ) revenue_data
) ranked_months
WHERE rank_no = 1;

-- Q15. Products whose sales rank improved

SELECT
    *
FROM (
    SELECT
        product_id,
        sales_month,
        sales_rank,
        LAG(sales_rank) OVER (
            PARTITION BY product_id
            ORDER BY sales_month
        ) AS previous_rank
    FROM monthly_product_ranks
) rank_data
WHERE sales_rank < previous_rank;

-- Q16. Cumulative orders placed per day

SELECT
    DATE(created_at) AS order_day,
    COUNT(*) AS daily_orders,
    SUM(COUNT(*)) OVER (
        ORDER BY DATE(created_at)
    ) AS cumulative_orders
FROM orders
GROUP BY DATE(created_at);

-- Q17. Seller revenue percentile ranking

SELECT
    seller_id,
    total_revenue,
    PERCENT_RANK() OVER (
        ORDER BY total_revenue
    ) AS percentile_rank
FROM (
    SELECT
        p.seller_id,
        SUM(oi.quantity * oi.unit_price) AS total_revenue
    FROM products p
    JOIN order_items oi ON p.product_id = oi.product_id
    GROUP BY p.seller_id
) seller_revenue;

-- Q18. Top 3 sellers by revenue within each category

SELECT *
FROM (
    SELECT
        c.category_name,
        p.seller_id,
        SUM(oi.quantity * oi.unit_price) AS revenue,
        DENSE_RANK() OVER (
            PARTITION BY c.category_id
            ORDER BY SUM(oi.quantity * oi.unit_price) DESC
        ) AS rank_no
    FROM products p
    JOIN product_categories pc ON p.product_id = pc.product_id
    JOIN categories c ON pc.category_id = c.category_id
    JOIN order_items oi ON p.product_id = oi.product_id
    GROUP BY c.category_id, c.category_name, p.seller_id
) ranked_sellers
WHERE rank_no <= 3;

-- Q19. Compare customer average order value with platform average

SELECT
    customer_id,
    AVG(total_amount) AS customer_average,
    AVG(AVG(total_amount)) OVER () AS platform_average
FROM orders
GROUP BY customer_id;

-- Q20. Remove duplicate cart items keeping latest entry

SELECT *
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY cart_id, product_id
               ORDER BY added_at DESC
           ) AS rn
    FROM cart_items
) duplicate_check
WHERE rn = 1;