-- Purpose: Year-over-year growth for each month of 2018, plus the January to August total.
-- Business question: How much bigger is the business than in the same month a year earlier?
-- Note: Months are matched by date, not with LAG(12), because November 2016 has no orders.

WITH monthly AS (
    SELECT
        CAST(SUBSTR(order_year_month, 1, 4) AS INTEGER) AS order_year,
        SUBSTR(order_year_month, 6, 2)                  AS order_month,
        COUNT(*)                                        AS orders,
        SUM(revenue)                                    AS revenue
    FROM orders
    WHERE order_status NOT IN ('canceled', 'unavailable')
      AND order_year_month BETWEEN '2017-01' AND '2018-08'
    GROUP BY order_year_month
),
paired AS (
    SELECT
        this_year.order_month,
        last_year.orders  AS orders_2017,
        this_year.orders  AS orders_2018,
        last_year.revenue AS revenue_2017,
        this_year.revenue AS revenue_2018
    FROM monthly AS this_year
    INNER JOIN monthly AS last_year
        ON last_year.order_month = this_year.order_month
       AND last_year.order_year = this_year.order_year - 1
),
with_total AS (
    SELECT * FROM paired
    UNION ALL
    SELECT
        'Jan-Aug',
        SUM(orders_2017),
        SUM(orders_2018),
        SUM(revenue_2017),
        SUM(revenue_2018)
    FROM paired
)
SELECT
    order_month,
    orders_2017,
    orders_2018,
    ROUND(revenue_2017, 2)                                         AS revenue_2017,
    ROUND(revenue_2018, 2)                                         AS revenue_2018,
    ROUND(100.0 * (orders_2018 - orders_2017) / orders_2017, 1)    AS orders_yoy_pct,
    ROUND(100.0 * (revenue_2018 - revenue_2017) / revenue_2017, 1) AS revenue_yoy_pct
FROM with_total
ORDER BY order_month;
