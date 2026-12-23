-- Purpose: Monthly delivery time, late rate and review score.
-- Business question: Does delivery quality hold up when order volume peaks?

SELECT
    o.order_year_month,
    COUNT(*)                            AS delivered_orders,
    ROUND(AVG(o.delivery_time_days), 1) AS avg_delivery_days,
    ROUND(100.0 * AVG(o.is_late), 2)    AS late_pct,
    ROUND(AVG(r.review_score), 2)       AS avg_review_score
FROM orders AS o
LEFT JOIN order_reviews AS r ON r.order_id = o.order_id
WHERE o.is_late IS NOT NULL
  AND o.order_year_month BETWEEN '2017-01' AND '2018-08'
GROUP BY o.order_year_month
ORDER BY o.order_year_month;
