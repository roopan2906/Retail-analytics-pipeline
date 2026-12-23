-- Purpose: Time between the first and second order of repeat customers.
-- Business question: When is the best moment to send a win-back or cross-sell offer?

WITH numbered AS (
    SELECT
        c.customer_unique_id,
        o.recency_days,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id ORDER BY o.order_purchase_timestamp, o.order_id
        ) AS order_number
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
gaps AS (
    SELECT first_order.recency_days - second_order.recency_days AS gap_days
    FROM numbered AS first_order
    INNER JOIN numbered AS second_order
        ON second_order.customer_unique_id = first_order.customer_unique_id
       AND second_order.order_number = 2
    WHERE first_order.order_number = 1
),
labelled AS (
    SELECT
        gap_days,
        CASE
            WHEN gap_days = 0 THEN '1. Same day'
            WHEN gap_days <= 7 THEN '2. 1-7 days'
            WHEN gap_days <= 30 THEN '3. 8-30 days'
            WHEN gap_days <= 90 THEN '4. 31-90 days'
            WHEN gap_days <= 180 THEN '5. 91-180 days'
            ELSE '6. Over 180 days'
        END AS time_to_second_order
    FROM gaps
)
SELECT
    time_to_second_order,
    COUNT(*)                                                     AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)           AS share_pct,
    ROUND(100.0 * SUM(COUNT(*)) OVER (ORDER BY time_to_second_order)
        / SUM(COUNT(*)) OVER (), 1)                              AS cumulative_share_pct
FROM labelled
GROUP BY time_to_second_order
ORDER BY time_to_second_order;
