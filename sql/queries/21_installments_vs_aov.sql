-- Purpose: Order value of credit card orders by number of installments.
-- Business question: Do installment plans go together with larger purchases?

WITH card_orders AS (
    SELECT
        o.order_id,
        o.revenue,
        MAX(p.payment_installments) AS installments
    FROM orders AS o
    INNER JOIN order_payments AS p ON p.order_id = o.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
      AND p.payment_type = 'credit_card'
    GROUP BY o.order_id, o.revenue
),
labeled AS (
    SELECT
        revenue,
        CASE
            WHEN installments = 1 THEN '1. Paid at once'
            WHEN installments <= 3 THEN '2. 2-3 installments'
            WHEN installments <= 6 THEN '3. 4-6 installments'
            WHEN installments <= 9 THEN '4. 7-9 installments'
            ELSE '5. 10+ installments'
        END AS installment_plan
    FROM card_orders
)
SELECT
    installment_plan,
    COUNT(*)                                                   AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)         AS order_share_pct,
    ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS revenue_share_pct,
    ROUND(AVG(revenue), 2)                                     AS avg_order_value
FROM labeled
GROUP BY installment_plan
ORDER BY installment_plan;
