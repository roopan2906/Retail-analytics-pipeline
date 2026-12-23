-- Purpose: Payment method share and the order value of orders paid mainly with each method.
-- Business question: Which payment methods matter most, and which go with bigger baskets?
-- Note: The main method of an order is the one that covers the largest amount.

WITH net_payments AS (
    SELECT
        p.order_id,
        p.payment_type,
        SUM(p.payment_value) AS paid
    FROM order_payments AS p
    INNER JOIN orders AS o ON o.order_id = p.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY p.order_id, p.payment_type
),
ranked AS (
    SELECT
        *,
        SUM(paid) OVER (PARTITION BY order_id) AS order_value,
        ROW_NUMBER() OVER (
            PARTITION BY order_id ORDER BY paid DESC, payment_type
        ) AS method_rank
    FROM net_payments
)
SELECT
    payment_type,
    ROUND(SUM(paid), 2)                                       AS payment_value,
    ROUND(100.0 * SUM(paid) / SUM(SUM(paid)) OVER (), 2)      AS value_share_pct,
    COUNT(*)                                                  AS orders_using_method,
    SUM(CASE WHEN method_rank = 1 THEN 1 ELSE 0 END)          AS orders_as_main_method,
    ROUND(AVG(CASE WHEN method_rank = 1 THEN order_value END), 2) AS avg_order_value
FROM ranked
GROUP BY payment_type
ORDER BY payment_value DESC;
