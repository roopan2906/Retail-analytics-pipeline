-- Purpose: The five best and five worst reviewed categories with at least 100 reviews.
-- Business question: Which categories need quality control, and which ones set the standard?
-- Note: Each order counts once per category. The score rates the whole order.

WITH category_orders AS (
    SELECT DISTINCT
        p.product_category,
        oi.order_id
    FROM order_items AS oi
    INNER JOIN products AS p ON p.product_id = oi.product_id
),
category_scores AS (
    SELECT
        co.product_category,
        COUNT(*)                                                         AS reviews,
        AVG(r.review_score)                                              AS avg_review_score,
        100.0 * AVG(CASE WHEN r.review_bucket = 'negative' THEN 1 ELSE 0 END) AS negative_pct,
        100.0 * AVG(o.is_late)                                           AS late_pct
    FROM category_orders AS co
    INNER JOIN orders AS o ON o.order_id = co.order_id
    INNER JOIN order_reviews AS r ON r.order_id = co.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY co.product_category
    HAVING COUNT(*) >= 100
),
ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (ORDER BY avg_review_score DESC, product_category) AS best_rank,
        ROW_NUMBER() OVER (ORDER BY avg_review_score, product_category)      AS worst_rank
    FROM category_scores
)
SELECT
    CASE WHEN best_rank <= 5 THEN 'Best' ELSE 'Worst' END AS list,
    product_category,
    reviews,
    ROUND(avg_review_score, 2) AS avg_review_score,
    ROUND(negative_pct, 1)     AS negative_pct,
    ROUND(late_pct, 1)         AS late_pct
FROM ranked
WHERE best_rank <= 5 OR worst_rank <= 5
ORDER BY best_rank;
