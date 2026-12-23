-- Purpose: Orders and payment value by final order status.
-- Business question: How many orders fail, and how much money do they represent?

SELECT
    order_status,
    CASE
        WHEN order_status = 'delivered' THEN 'Completed'
        WHEN order_status IN ('canceled', 'unavailable') THEN 'Failed'
        ELSE 'Not delivered yet'
    END                                                AS outcome,
    COUNT(*)                                           AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS order_share_pct,
    ROUND(SUM(revenue), 2)                             AS payment_value,
    ROUND(AVG(revenue), 2)                             AS avg_order_value
FROM orders
GROUP BY order_status
ORDER BY orders DESC;
