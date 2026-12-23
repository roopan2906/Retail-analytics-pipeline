-- Purpose: Established sellers whose review score or late rate is far worse than the marketplace.
-- Business question: Which sellers should be coached or suspended first?
-- Note: Covers sellers with at least 50 orders. A seller is at risk when its review score is
--       below 3.5 or its late rate is more than double the marketplace average.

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
scorecard AS (
    SELECT
        so.seller_id,
        COUNT(*)                AS orders,
        SUM(so.product_revenue) AS product_revenue,
        AVG(r.review_score)     AS avg_review_score,
        100.0 * AVG(o.is_late)  AS late_pct,
        AVG(o.dispatch_days)    AS avg_dispatch_days
    FROM seller_orders AS so
    INNER JOIN orders AS o ON o.order_id = so.order_id
    LEFT JOIN order_reviews AS r ON r.order_id = so.order_id
    GROUP BY so.seller_id
    HAVING COUNT(*) >= 50
),
flagged AS (
    SELECT
        *,
        100.0 * product_revenue / (SELECT SUM(product_revenue) FROM seller_orders)
            AS revenue_share_pct,
        CASE WHEN avg_review_score < 3.5 THEN 1 ELSE 0 END AS has_low_reviews,
        CASE
            WHEN late_pct > 2 * (SELECT 100.0 * AVG(is_late) FROM orders) THEN 1 ELSE 0
        END AS has_high_late_rate
    FROM scorecard
)
SELECT
    ROW_NUMBER() OVER (ORDER BY flagged.product_revenue DESC) AS risk_rank,
    flagged.seller_id,
    s.seller_state,
    flagged.orders,
    ROUND(flagged.product_revenue, 2)   AS product_revenue,
    ROUND(SUM(flagged.revenue_share_pct) OVER (ORDER BY flagged.product_revenue DESC), 2)
        AS cumulative_share_pct,
    ROUND(flagged.avg_review_score, 2)  AS avg_review_score,
    ROUND(flagged.late_pct, 1)          AS late_pct,
    ROUND(flagged.avg_dispatch_days, 1) AS avg_dispatch_days,
    CASE
        WHEN has_low_reviews = 1 AND has_high_late_rate = 1 THEN 'Low reviews and late'
        WHEN has_low_reviews = 1 THEN 'Low reviews'
        ELSE 'Late'
    END AS risk_reason
FROM flagged
INNER JOIN sellers AS s ON s.seller_id = flagged.seller_id
WHERE has_low_reviews = 1 OR has_high_late_rate = 1
ORDER BY risk_rank;
