-- Purpose: Top 10 sellers by product revenue, with review score and late-delivery rate.
-- Business question: Who are the most valuable sellers, and do they also keep customers happy?
-- Note: Product revenue is item price without freight. Each order counts once per seller.

WITH seller_orders AS (
    SELECT
        oi.seller_id,
        oi.order_id,
        SUM(oi.price) AS product_revenue
    FROM order_items AS oi
    INNER JOIN orders AS o ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY oi.seller_id, oi.order_id
),
seller_totals AS (
    SELECT
        so.seller_id,
        COUNT(*)                AS orders,
        SUM(so.product_revenue) AS product_revenue,
        AVG(r.review_score)     AS avg_review_score,
        100.0 * AVG(o.is_late)  AS late_pct
    FROM seller_orders AS so
    INNER JOIN orders AS o ON o.order_id = so.order_id
    LEFT JOIN order_reviews AS r ON r.order_id = so.order_id
    GROUP BY so.seller_id
),
ranked AS (
    SELECT
        *,
        RANK() OVER (ORDER BY product_revenue DESC)            AS revenue_rank,
        100.0 * product_revenue / SUM(product_revenue) OVER () AS revenue_share_pct
    FROM seller_totals
)
SELECT
    ranked.revenue_rank,
    ranked.seller_id,
    s.seller_city,
    s.seller_state,
    ranked.orders,
    ROUND(ranked.product_revenue, 2)   AS product_revenue,
    ROUND(ranked.revenue_share_pct, 2) AS revenue_share_pct,
    ROUND(ranked.avg_review_score, 2)  AS avg_review_score,
    ROUND(ranked.late_pct, 1)          AS late_pct
FROM ranked
INNER JOIN sellers AS s ON s.seller_id = ranked.seller_id
WHERE ranked.revenue_rank <= 10
ORDER BY ranked.revenue_rank;
