-- Purpose: Monthly orders and revenue from new versus returning customers.
-- Business question: Does growth depend on constantly acquiring new customers?

WITH numbered AS (
    SELECT
        o.order_year_month,
        o.revenue,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id ORDER BY o.order_purchase_timestamp, o.order_id
        ) AS order_number
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
)
SELECT
    order_year_month,
    SUM(CASE WHEN order_number = 1 THEN 1 ELSE 0 END)                       AS new_customer_orders,
    SUM(CASE WHEN order_number > 1 THEN 1 ELSE 0 END)                       AS returning_orders,
    ROUND(100.0 * AVG(CASE WHEN order_number > 1 THEN 1 ELSE 0 END), 2)     AS returning_order_pct,
    ROUND(SUM(CASE WHEN order_number = 1 THEN revenue ELSE 0 END), 2)       AS new_revenue,
    ROUND(SUM(CASE WHEN order_number > 1 THEN revenue ELSE 0 END), 2)       AS returning_revenue
FROM numbered
WHERE order_year_month BETWEEN '2017-01' AND '2018-08'
GROUP BY order_year_month
ORDER BY order_year_month;
