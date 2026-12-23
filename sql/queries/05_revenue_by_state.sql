-- Purpose: Net revenue, orders, customers and order value for each customer state.
-- Business question: Which states drive revenue, and how concentrated is demand?

WITH state_totals AS (
    SELECT
        c.customer_state,
        COUNT(*)                             AS orders,
        COUNT(DISTINCT c.customer_unique_id) AS customers,
        SUM(o.revenue)                       AS revenue,
        AVG(o.revenue)                       AS avg_order_value
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_state
)
SELECT
    RANK() OVER (ORDER BY revenue DESC)                  AS revenue_rank,
    customer_state,
    orders,
    customers,
    ROUND(revenue, 2)                                    AS revenue,
    ROUND(100.0 * revenue / SUM(revenue) OVER (), 2)     AS revenue_share_pct,
    ROUND(100.0 * SUM(revenue) OVER (ORDER BY revenue DESC)
        / SUM(revenue) OVER (), 2)                       AS cumulative_share_pct,
    ROUND(avg_order_value, 2)                            AS avg_order_value
FROM state_totals
ORDER BY revenue_rank;
