-- Purpose: Monthly net revenue with month-over-month growth, moving average and running total.
-- Business question: Is revenue growing, and is the growth steady or driven by one-off peaks?
-- Note: Covers January 2017 to August 2018. Months outside this range hold only partial data.

WITH monthly AS (
    SELECT
        order_year_month,
        COUNT(*)     AS orders,
        SUM(revenue) AS revenue
    FROM orders
    WHERE order_status NOT IN ('canceled', 'unavailable')
      AND order_year_month BETWEEN '2017-01' AND '2018-08'
    GROUP BY order_year_month
)
SELECT
    order_year_month,
    orders,
    ROUND(revenue, 2) AS revenue,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY order_year_month))
        / LAG(revenue) OVER (ORDER BY order_year_month), 1) AS mom_growth_pct,
    ROUND(AVG(revenue) OVER (
        ORDER BY order_year_month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2) AS revenue_3_month_avg,
    ROUND(SUM(revenue) OVER (ORDER BY order_year_month), 2) AS cumulative_revenue
FROM monthly
ORDER BY order_year_month;
