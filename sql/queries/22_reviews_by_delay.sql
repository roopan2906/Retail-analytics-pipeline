-- Purpose: Review score distribution by how early or late the order arrived.
-- Business question: How quickly does customer satisfaction fall when a delivery is late?

WITH delivered AS (
    SELECT
        r.review_score,
        r.review_bucket,
        CASE
            WHEN o.delay_days <= -8 THEN '1. More than 7 days early'
            WHEN o.delay_days <= -1 THEN '2. 1-7 days early'
            WHEN o.delay_days = 0 THEN '3. On the promised day'
            WHEN o.delay_days <= 3 THEN '4. 1-3 days late'
            WHEN o.delay_days <= 7 THEN '5. 4-7 days late'
            ELSE '6. More than 7 days late'
        END AS arrival
    FROM orders AS o
    INNER JOIN order_reviews AS r ON r.order_id = o.order_id
    WHERE o.delay_days IS NOT NULL
)
SELECT
    arrival,
    COUNT(*)                                                                    AS reviews,
    ROUND(AVG(review_score), 2)                                                 AS avg_review_score,
    ROUND(100.0 * AVG(CASE WHEN review_bucket = 'positive' THEN 1 ELSE 0 END), 1) AS positive_pct,
    ROUND(100.0 * AVG(CASE WHEN review_bucket = 'neutral' THEN 1 ELSE 0 END), 1)  AS neutral_pct,
    ROUND(100.0 * AVG(CASE WHEN review_bucket = 'negative' THEN 1 ELSE 0 END), 1) AS negative_pct,
    ROUND(100.0 * AVG(CASE WHEN review_score = 1 THEN 1 ELSE 0 END), 1)           AS one_star_pct,
    ROUND(100.0 * SUM(CASE WHEN review_bucket = 'negative' THEN 1 ELSE 0 END)
        / SUM(SUM(CASE WHEN review_bucket = 'negative' THEN 1 ELSE 0 END)) OVER (), 1)
        AS share_of_all_negative_pct
FROM delivered
GROUP BY arrival
ORDER BY arrival;
