-- Purpose: Split delivery time into seller dispatch and carrier transit, on-time versus late.
-- Business question: Are late deliveries caused by slow sellers or by slow carriers?
-- Note: A seller misses the deadline when any item reaches the carrier after shipping_limit_date.

WITH order_handover AS (
    SELECT
        o.order_id,
        o.is_late,
        o.dispatch_days,
        o.transit_days,
        MAX(CASE
            WHEN o.order_delivered_carrier_date > oi.shipping_limit_date THEN 1 ELSE 0
        END) AS seller_missed_deadline
    FROM orders AS o
    INNER JOIN order_items AS oi ON oi.order_id = o.order_id
    WHERE o.is_late IS NOT NULL
    GROUP BY o.order_id, o.is_late, o.dispatch_days, o.transit_days
)
SELECT
    CASE WHEN is_late = 1 THEN 'Late' ELSE 'On time' END AS delivery_result,
    COUNT(*)                                             AS orders,
    ROUND(AVG(dispatch_days), 2)                         AS avg_dispatch_days,
    ROUND(AVG(transit_days), 2)                          AS avg_transit_days,
    ROUND(100.0 * AVG(seller_missed_deadline), 1)        AS seller_missed_deadline_pct
FROM order_handover
GROUP BY is_late
ORDER BY is_late;
