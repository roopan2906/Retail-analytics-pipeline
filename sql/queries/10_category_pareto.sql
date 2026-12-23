-- Purpose: ABC (Pareto) classification of categories by cumulative product revenue.
-- Business question: How many categories produce 80 percent of sales, and how long is the tail?

WITH category_totals AS (
    SELECT
        p.product_category,
        SUM(oi.price) AS product_revenue
    FROM order_items AS oi
    INNER JOIN orders AS o ON o.order_id = oi.order_id
    INNER JOIN products AS p ON p.product_id = oi.product_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY p.product_category
),
cumulative AS (
    SELECT
        product_category,
        product_revenue,
        100.0 * (SUM(product_revenue) OVER (ORDER BY product_revenue DESC) - product_revenue)
            / SUM(product_revenue) OVER () AS share_before_pct
    FROM category_totals
),
classified AS (
    SELECT
        product_category,
        product_revenue,
        CASE
            WHEN share_before_pct < 80 THEN 'A (first 80 pct)'
            WHEN share_before_pct < 95 THEN 'B (next 15 pct)'
            ELSE 'C (last 5 pct)'
        END AS abc_class
    FROM cumulative
)
SELECT
    abc_class,
    COUNT(*)                                                          AS categories,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)                AS category_share_pct,
    ROUND(SUM(product_revenue), 2)                                    AS product_revenue,
    ROUND(100.0 * SUM(product_revenue)
        / SUM(SUM(product_revenue)) OVER (), 1)                       AS revenue_share_pct
FROM classified
GROUP BY abc_class
ORDER BY abc_class;
