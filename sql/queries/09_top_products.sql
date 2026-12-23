-- Purpose: Top 10 individual products by product revenue, ranked again within their category.
-- Business question: Which products must never go out of stock?

WITH product_totals AS (
    SELECT
        p.product_id,
        p.product_category,
        COUNT(DISTINCT oi.order_id)  AS orders,
        COUNT(*)                     AS units_sold,
        COUNT(DISTINCT oi.seller_id) AS sellers,
        SUM(oi.price)                AS product_revenue,
        AVG(oi.price)                AS avg_price
    FROM order_items AS oi
    INNER JOIN orders AS o ON o.order_id = oi.order_id
    INNER JOIN products AS p ON p.product_id = oi.product_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY p.product_id, p.product_category
),
ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (ORDER BY product_revenue DESC, product_id) AS revenue_rank,
        ROW_NUMBER() OVER (
            PARTITION BY product_category ORDER BY product_revenue DESC, product_id
        ) AS rank_in_category
    FROM product_totals
)
SELECT
    revenue_rank,
    product_id,
    product_category,
    rank_in_category,
    orders,
    units_sold,
    sellers,
    ROUND(avg_price, 2)       AS avg_price,
    ROUND(product_revenue, 2) AS product_revenue
FROM ranked
WHERE revenue_rank <= 10
ORDER BY revenue_rank;
