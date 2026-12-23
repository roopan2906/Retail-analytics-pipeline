-- Purpose: Top 15 cities by net revenue, with their weight inside their own state.
-- Business question: Which cities deserve dedicated marketing or logistics investment?

WITH city_totals AS (
    SELECT
        c.customer_state,
        c.customer_city,
        COUNT(*)       AS orders,
        SUM(o.revenue) AS revenue,
        AVG(o.revenue) AS avg_order_value
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_state, c.customer_city
),
ranked AS (
    SELECT
        *,
        RANK() OVER (ORDER BY revenue DESC)                              AS revenue_rank,
        100.0 * revenue / SUM(revenue) OVER ()                           AS share_of_total_pct,
        100.0 * revenue / SUM(revenue) OVER (PARTITION BY customer_state) AS share_of_state_pct
    FROM city_totals
)
SELECT
    revenue_rank,
    customer_city,
    customer_state,
    orders,
    ROUND(revenue, 2)            AS revenue,
    ROUND(share_of_total_pct, 2) AS share_of_total_pct,
    ROUND(share_of_state_pct, 2) AS share_of_state_pct,
    ROUND(avg_order_value, 2)    AS avg_order_value
FROM ranked
WHERE revenue_rank <= 15
ORDER BY revenue_rank;
