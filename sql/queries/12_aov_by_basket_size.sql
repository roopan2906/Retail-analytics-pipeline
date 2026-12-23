-- Purpose: Order value and freight by number of items in the basket.
-- Business question: How much would bundling (more items per order) raise the order value?

WITH baskets AS (
    SELECT
        o.order_id,
        o.revenue,
        COUNT(*)                      AS items,
        COUNT(DISTINCT oi.product_id) AS different_products,
        SUM(oi.freight_value)         AS freight
    FROM orders AS o
    INNER JOIN order_items AS oi ON oi.order_id = o.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY o.order_id, o.revenue
),
labelled AS (
    SELECT
        *,
        CASE
            WHEN items = 1 THEN '1 item'
            WHEN items = 2 THEN '2 items'
            WHEN items = 3 THEN '3 items'
            ELSE '4+ items'
        END AS basket_size
    FROM baskets
)
SELECT
    basket_size,
    COUNT(*)                                           AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS order_share_pct,
    ROUND(AVG(revenue), 2)                             AS avg_order_value,
    ROUND(1.0 * SUM(revenue) / SUM(items), 2)          AS revenue_per_item,
    ROUND(1.0 * SUM(freight) / SUM(items), 2)          AS freight_per_item,
    ROUND(100.0 * AVG(CASE WHEN different_products > 1 THEN 1 ELSE 0 END), 1)
        AS mixed_basket_pct
FROM labelled
GROUP BY basket_size
ORDER BY basket_size;
