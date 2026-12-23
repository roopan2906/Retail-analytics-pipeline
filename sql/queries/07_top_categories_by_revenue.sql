-- Purpose: Top 10 product categories by product revenue.
-- Business question: Which categories bring in the most money?
-- Note: Product revenue is item price without freight, because payments cover whole orders.

WITH category_totals AS (
    SELECT
        p.product_category,
        COUNT(DISTINCT oi.order_id) AS orders,
        COUNT(*)                    AS items_sold,
        SUM(oi.price)               AS product_revenue,
        AVG(oi.price)               AS avg_item_price
    FROM order_items AS oi
    INNER JOIN orders AS o ON o.order_id = oi.order_id
    INNER JOIN products AS p ON p.product_id = oi.product_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY p.product_category
),
ranked AS (
    SELECT
        *,
        RANK() OVER (ORDER BY product_revenue DESC)            AS revenue_rank,
        RANK() OVER (ORDER BY orders DESC)                     AS order_rank,
        100.0 * product_revenue / SUM(product_revenue) OVER () AS revenue_share_pct
    FROM category_totals
)
SELECT
    revenue_rank,
    product_category,
    ROUND(product_revenue, 2)   AS product_revenue,
    ROUND(revenue_share_pct, 2) AS revenue_share_pct,
    orders,
    order_rank,
    items_sold,
    ROUND(avg_item_price, 2)    AS avg_item_price
FROM ranked
WHERE revenue_rank <= 10
ORDER BY revenue_rank;
