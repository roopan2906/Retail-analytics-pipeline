-- Purpose: Monthly average and median order value.
-- Business question: Do customers spend more per order over time, or does growth come from volume?
-- Note: The median is the middle row (or the mean of the two middle rows) of each month.

WITH ordered AS (
    SELECT
        order_year_month,
        revenue,
        ROW_NUMBER() OVER (PARTITION BY order_year_month ORDER BY revenue) AS position,
        COUNT(*) OVER (PARTITION BY order_year_month)                      AS orders
    FROM orders
    WHERE order_status NOT IN ('canceled', 'unavailable')
      AND order_year_month BETWEEN '2017-01' AND '2018-08'
      AND revenue IS NOT NULL
),
monthly AS (
    SELECT
        order_year_month,
        MAX(orders)  AS orders,
        AVG(revenue) AS avg_order_value,
        AVG(CASE
            WHEN position IN ((orders + 1) / 2, (orders + 2) / 2) THEN revenue
        END) AS median_order_value
    FROM ordered
    GROUP BY order_year_month
)
SELECT
    order_year_month,
    orders,
    ROUND(avg_order_value, 2)    AS avg_order_value,
    ROUND(median_order_value, 2) AS median_order_value,
    ROUND(avg_order_value - LAG(avg_order_value) OVER (ORDER BY order_year_month), 2)
        AS aov_change
FROM monthly
ORDER BY order_year_month;
