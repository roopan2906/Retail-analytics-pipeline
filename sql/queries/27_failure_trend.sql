-- Purpose: Monthly rate of canceled and unavailable orders, and the payments they represent.
-- Business question: Is the order failure rate improving, and which failure type dominates?

SELECT
    order_year_month,
    COUNT(*)                                                         AS all_orders,
    SUM(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END)       AS canceled,
    SUM(CASE WHEN order_status = 'unavailable' THEN 1 ELSE 0 END)    AS unavailable,
    ROUND(100.0 * AVG(CASE
        WHEN order_status IN ('canceled', 'unavailable') THEN 1 ELSE 0
    END), 2)                                                         AS failure_pct,
    ROUND(SUM(CASE
        WHEN order_status IN ('canceled', 'unavailable') THEN revenue ELSE 0
    END), 2)                                                         AS lost_revenue
FROM orders
WHERE order_year_month BETWEEN '2017-01' AND '2018-08'
GROUP BY order_year_month
ORDER BY order_year_month;
