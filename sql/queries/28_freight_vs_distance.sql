-- Purpose: Freight cost, delivery time and late rate by seller-to-customer distance.
-- Business question: How much does distance add to freight cost and delivery time?
-- Note: Distance is a straight line between ZIP code areas. Items without coordinates are left out.

WITH shipped_items AS (
    SELECT
        oi.price,
        oi.freight_value,
        o.delivery_time_days,
        o.is_late,
        CASE
            WHEN oi.distance_km < 100 THEN '1. Under 100 km'
            WHEN oi.distance_km < 500 THEN '2. 100-499 km'
            WHEN oi.distance_km < 1000 THEN '3. 500-999 km'
            WHEN oi.distance_km < 2000 THEN '4. 1,000-1,999 km'
            ELSE '5. 2,000 km or more'
        END AS distance_band
    FROM order_items AS oi
    INNER JOIN orders AS o ON o.order_id = oi.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
      AND oi.distance_km IS NOT NULL
)
SELECT
    distance_band,
    COUNT(*)                                             AS items,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)   AS item_share_pct,
    ROUND(AVG(price), 2)                                 AS avg_price,
    ROUND(AVG(freight_value), 2)                         AS avg_freight,
    ROUND(100.0 * SUM(freight_value) / SUM(price), 1)    AS freight_pct_of_price,
    ROUND(AVG(delivery_time_days), 1)                    AS avg_delivery_days,
    ROUND(100.0 * AVG(is_late), 1)                       AS late_pct
FROM shipped_items
GROUP BY distance_band
ORDER BY distance_band;
