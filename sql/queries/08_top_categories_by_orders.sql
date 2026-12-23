-- Purpose: Top 10 product categories by number of orders, compared with their revenue rank.
-- Business question: Which categories attract the most buyers, and which of them earn little?

WITH category_totals AS (
    SELECT
        p.product_category,
        COUNT(DISTINCT oi.order_id) AS orders,
        SUM(oi.price)               AS product_revenue
    FROM order_items AS oi
    INNER JOIN orders AS o ON o.order_id = oi.order_id
    INNER JOIN products AS p ON p.product_id = oi.product_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY p.product_category
),
ranked AS (
    SELECT
        *,
        RANK() OVER (ORDER BY orders DESC)          AS order_rank,
        RANK() OVER (ORDER BY product_revenue DESC) AS revenue_rank
    FROM category_totals
)
SELECT
    order_rank,
    product_category,
    orders,
    revenue_rank,
    order_rank - revenue_rank                AS rank_gap,
    ROUND(product_revenue, 2)                AS product_revenue,
    ROUND(1.0 * product_revenue / orders, 2) AS product_revenue_per_order
FROM ranked
WHERE order_rank <= 10
ORDER BY order_rank;
