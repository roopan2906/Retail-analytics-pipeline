-- Purpose: Delivery speed, late rate and review score for each customer state.
-- Business question: Where does delivery fail customers most often?

WITH state_delivery AS (
    SELECT
        c.customer_state,
        COUNT(*)                  AS delivered_orders,
        SUM(o.is_late)            AS late_orders,
        AVG(o.delivery_time_days) AS avg_delivery_days,
        100.0 * AVG(o.is_late)    AS late_pct,
        AVG(r.review_score)       AS avg_review_score
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    LEFT JOIN order_reviews AS r ON r.order_id = o.order_id
    WHERE o.is_late IS NOT NULL
    GROUP BY c.customer_state
)
SELECT
    RANK() OVER (ORDER BY late_pct DESC)                      AS late_rank,
    customer_state,
    delivered_orders,
    late_orders,
    ROUND(late_pct, 2)                                        AS late_pct,
    ROUND(100.0 * late_orders / SUM(late_orders) OVER (), 2)  AS share_of_all_late_pct,
    ROUND(avg_delivery_days, 1)                               AS avg_delivery_days,
    ROUND(avg_review_score, 2)                                AS avg_review_score
FROM state_delivery
ORDER BY late_rank;
