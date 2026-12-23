-- Purpose: Size and value of each RFM (recency, frequency, monetary) customer segment.
-- Business question: Which customer groups should we reward, win back or leave alone?
-- Note: Scores and segment rules are defined in the customer_rfm view (sql/schema.sql).

SELECT
    segment,
    COUNT(*)                                                     AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)           AS customer_share_pct,
    ROUND(AVG(recency_days), 0)                                  AS avg_recency_days,
    ROUND(AVG(frequency), 2)                                     AS avg_orders,
    ROUND(AVG(monetary), 2)                                      AS avg_revenue,
    ROUND(SUM(monetary), 2)                                      AS revenue,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 2) AS revenue_share_pct
FROM customer_rfm
GROUP BY segment
ORDER BY revenue DESC;
