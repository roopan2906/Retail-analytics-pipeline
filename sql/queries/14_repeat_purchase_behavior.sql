-- Purpose: Customers and revenue by number of orders placed.
-- Business question: How dependent is the business on one-time buyers?

WITH customer_totals AS (
    SELECT
        c.customer_unique_id,
        COUNT(*)       AS orders,
        SUM(o.revenue) AS revenue
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
),
labelled AS (
    SELECT
        *,
        CASE
            WHEN orders = 1 THEN '1 order'
            WHEN orders = 2 THEN '2 orders'
            ELSE '3+ orders'
        END AS order_band
    FROM customer_totals
)
SELECT
    order_band,
    COUNT(*)                                                     AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)           AS customer_share_pct,
    ROUND(SUM(revenue), 2)                                       AS revenue,
    ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2)   AS revenue_share_pct,
    ROUND(AVG(revenue), 2)                                       AS revenue_per_customer
FROM labelled
GROUP BY order_band
ORDER BY order_band;
