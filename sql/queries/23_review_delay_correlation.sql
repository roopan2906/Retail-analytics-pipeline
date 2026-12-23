-- Purpose: Pearson correlation of the review score with three delivery measures.
-- Business question: Which delivery measure is most closely linked to customer satisfaction?
-- Note: Computed from sums, because CORR() does not exist in SQLite. Range: -1 to 1.

WITH pairs AS (
    SELECT 'delay_days' AS delivery_measure, 1.0 * o.delay_days AS x, 1.0 * r.review_score AS y
    FROM orders AS o
    INNER JOIN order_reviews AS r ON r.order_id = o.order_id
    WHERE o.delay_days IS NOT NULL
    UNION ALL
    SELECT 'delivery_time_days', 1.0 * o.delivery_time_days, 1.0 * r.review_score
    FROM orders AS o
    INNER JOIN order_reviews AS r ON r.order_id = o.order_id
    WHERE o.delivery_time_days IS NOT NULL
    UNION ALL
    SELECT 'is_late', 1.0 * o.is_late, 1.0 * r.review_score
    FROM orders AS o
    INNER JOIN order_reviews AS r ON r.order_id = o.order_id
    WHERE o.is_late IS NOT NULL
)
SELECT
    delivery_measure,
    COUNT(*) AS orders,
    ROUND(
        (COUNT(*) * SUM(x * y) - SUM(x) * SUM(y))
        / (SQRT(COUNT(*) * SUM(x * x) - SUM(x) * SUM(x))
            * SQRT(COUNT(*) * SUM(y * y) - SUM(y) * SUM(y))),
        3
    ) AS correlation_with_review_score
FROM pairs
GROUP BY delivery_measure
ORDER BY correlation_with_review_score;
