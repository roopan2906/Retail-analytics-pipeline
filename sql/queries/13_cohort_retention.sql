-- Purpose: Monthly cohort retention: share of new customers who order again 1 to 12 months later.
-- Business question: Do customers come back, and are newer cohorts more loyal than older ones?
-- Note: Values are percentages of the cohort. NULL means the month is outside the data window.

WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        o.order_year_month,
        CAST(SUBSTR(o.order_year_month, 1, 4) AS INTEGER) * 12
            + CAST(SUBSTR(o.order_year_month, 6, 2) AS INTEGER) AS month_index
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
      AND o.order_year_month <= '2018-08'
),
with_cohort AS (
    SELECT
        customer_unique_id,
        month_index,
        MIN(order_year_month) OVER (PARTITION BY customer_unique_id) AS cohort_month,
        MIN(month_index) OVER (PARTITION BY customer_unique_id)      AS cohort_index,
        MAX(month_index) OVER ()                                     AS last_index
    FROM customer_orders
),
activity AS (
    SELECT DISTINCT
        customer_unique_id,
        cohort_month,
        month_index - cohort_index AS month_offset,
        last_index - cohort_index  AS months_observed
    FROM with_cohort
    WHERE cohort_month >= '2017-01'
)
SELECT
    cohort_month,
    SUM(CASE WHEN month_offset = 0 THEN 1 END) AS cohort_size,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 1 THEN 1 WHEN months_observed >= 1 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m1,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 2 THEN 1 WHEN months_observed >= 2 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m2,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 3 THEN 1 WHEN months_observed >= 3 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m3,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 4 THEN 1 WHEN months_observed >= 4 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m4,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 5 THEN 1 WHEN months_observed >= 5 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m5,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 6 THEN 1 WHEN months_observed >= 6 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m6,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 7 THEN 1 WHEN months_observed >= 7 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m7,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 8 THEN 1 WHEN months_observed >= 8 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m8,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 9 THEN 1 WHEN months_observed >= 9 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m9,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 10 THEN 1 WHEN months_observed >= 10 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m10,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 11 THEN 1 WHEN months_observed >= 11 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m11,
    ROUND(100.0 * SUM(CASE WHEN month_offset = 12 THEN 1 WHEN months_observed >= 12 THEN 0 END)
        / SUM(CASE WHEN month_offset = 0 THEN 1 END), 2) AS m12
FROM activity
GROUP BY cohort_month
ORDER BY cohort_month;
