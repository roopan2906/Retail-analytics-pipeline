-- Purpose: Sales, freight burden and satisfaction for budget, mid-range and premium items.
-- Business question: Which price segment earns the most, and where does freight hurt demand?
-- Note: Budget is under R$50, mid-range is R$50 to R$149.99, premium is R$150 or more.

WITH priced_items AS (
    SELECT
        oi.price,
        oi.freight_value,
        r.review_score,
        CASE
            WHEN oi.price < 50 THEN '1. Budget'
            WHEN oi.price < 150 THEN '2. Mid-range'
            ELSE '3. Premium'
        END AS price_segment
    FROM order_items AS oi
    INNER JOIN orders AS o ON o.order_id = oi.order_id
    LEFT JOIN order_reviews AS r ON r.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
)
SELECT
    price_segment,
    COUNT(*)                                               AS items,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)     AS item_share_pct,
    ROUND(SUM(price), 2)                                   AS product_revenue,
    ROUND(100.0 * SUM(price) / SUM(SUM(price)) OVER (), 1) AS revenue_share_pct,
    ROUND(AVG(price), 2)                                   AS avg_price,
    ROUND(AVG(freight_value), 2)                           AS avg_freight,
    ROUND(100.0 * SUM(freight_value) / SUM(price), 1)      AS freight_pct_of_price,
    ROUND(AVG(review_score), 2)                            AS avg_review_score
FROM priced_items
GROUP BY price_segment
ORDER BY price_segment;
