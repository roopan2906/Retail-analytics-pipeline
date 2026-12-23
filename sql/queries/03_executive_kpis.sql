-- Purpose: Headline KPIs for the executive dashboard page.
-- Business question: How big is the business, and how well does it serve its customers?
-- Note: gross_payments covers all orders. net_revenue leaves out canceled and unavailable orders.

SELECT
    (SELECT ROUND(SUM(payment_value), 2) FROM order_payments) AS gross_payments,
    ROUND(SUM(o.revenue), 2)                                  AS net_revenue,
    COUNT(*)                                                  AS orders,
    COUNT(DISTINCT c.customer_unique_id)                      AS customers,
    ROUND(AVG(o.revenue), 2)                                  AS avg_order_value,
    ROUND(100.0 * (1 - AVG(o.is_late)), 2)                    AS on_time_pct,
    ROUND(AVG(o.delivery_time_days), 2)                       AS avg_delivery_days,
    ROUND(AVG(r.review_score), 3)                             AS avg_review_score,
    (SELECT COUNT(*) FROM sellers)                            AS sellers,
    (SELECT COUNT(*) FROM products)                           AS products
FROM orders AS o
INNER JOIN customers AS c ON c.customer_id = o.customer_id
LEFT JOIN order_reviews AS r ON r.order_id = o.order_id
WHERE o.order_status NOT IN ('canceled', 'unavailable');
