# Business Recommendations

Five actions based on Olist orders from September 2016 to October 2018. Every number comes from a query in
[`sql/queries`](../sql/queries), and the results are in [`sql/results`](../sql/results).

**How to read the evidence:** the data shows links, not proven causes. Actions 2, 4 and 5 should therefore
start as controlled tests. "Net revenue" leaves out canceled and unavailable orders. "Product revenue" is the
item price without freight.

| # | Recommendation | Key number |
|---|---|---|
| 1 | Fix late deliveries at the carrier, starting with Rio de Janeiro | 6.8% of deliveries account for 32% of negative reviews |
| 2 | Win the second order within 30 days | 97% of customers ordered only once |
| 3 | Put weak sellers on an improvement plan | 43 sellers at risk, holding 5.9% of product revenue |
| 4 | Promote installments on premium products | 20% of items earn 56% of product revenue |
| 5 | Reduce the freight burden on small orders | Freight adds 47% to the price of budget items |

---

## 1. Fix late deliveries at the carrier, starting with Rio de Janeiro

**Insight.** Only 6.8% of delivered orders (6,534) arrive late, but they account for 32% of all negative reviews.
The average score falls from 4.03 on the promised day to 2.10 when an order is 4 to 7 days late, and to 1.70
after that. The delay happens mostly in transit: late orders spend 27.9 days with the carrier, compared with
8.0 days for on-time orders. In 72% of late orders the seller had handed over the parcel on time.

**Evidence.**
* [`22_reviews_by_delay.sql`](../sql/queries/22_reviews_by_delay.sql): scores and share of negative reviews by delay
* [`19_late_delivery_root_cause.sql`](../sql/queries/19_late_delivery_root_cause.sql): seller time versus carrier time
* [`17_delivery_by_state.sql`](../sql/queries/17_delivery_by_state.sql): Rio de Janeiro has 1,495 late orders, 23% of the total
* [EDA chart 13](../notebooks/figures/13_review_by_delay.png)

**Recommended action.**
* Renegotiate delivery targets with carriers on routes to Rio de Janeiro, and test a second carrier there.
* Warn customers before the promised date passes, and offer a voucher when an order is more than 3 days late.
* **Measure:** late rate in Rio de Janeiro, now 12.1%. Reaching the national average of 6.8% would have
  prevented about 660 late orders in this period.

---

## 2. Win the second order within 30 days

**Insight.** 97% of customers bought once, and they generate 94% of net revenue. In any month after the first
order, at most 0.7% of a cohort buys again. Customers who do return act quickly: 51% place their second order
within 30 days, and 30% do so on the same day.

**Evidence.**
* [`14_repeat_purchase_behavior.sql`](../sql/queries/14_repeat_purchase_behavior.sql): customers and revenue by number of orders
* [`13_cohort_retention.sql`](../sql/queries/13_cohort_retention.sql): monthly retention for each cohort
* [`15_time_to_second_order.sql`](../sql/queries/15_time_to_second_order.sql): time between the first and second order
* [`16_rfm_segmentation.sql`](../sql/queries/16_rfm_segmentation.sql): 14,642 recent one-time customers spent R$303 on average

**Recommended action.**
* Show related products on the order confirmation page, to capture same-day demand in one order.
* Send a personal offer in the first 30 days, starting with the 14,642 *New High-Value* customers. Keep a
  control group to measure the real effect.
* **Measure:** share of customers with a second order, now 3.0%. Each extra percentage point is about 950
  orders, or R$152K at the current average order value.

---

## 3. Put weak sellers on an improvement plan

**Insight.** 43 established sellers (50 or more orders) have a review score below 3.5 or a late rate more than
double the marketplace average. Together they hold 5.9% of product revenue. One of them is the fifth-largest
seller on the platform: it earned R$188K, but has a score of 3.49 and takes 11.9 days to hand over a parcel.
The average on-time order needs 3.0 days.

**Evidence.**
* [`30_seller_risk_scorecard.sql`](../sql/queries/30_seller_risk_scorecard.sql): all 43 sellers with the reason for the flag
* [`02_top_sellers.sql`](../sql/queries/02_top_sellers.sql): the fifth-largest seller compared with the other top sellers
* [`19_late_delivery_root_cause.sql`](../sql/queries/19_late_delivery_root_cause.sql): sellers miss the handover deadline in 28% of late orders, but only 8% of on-time orders

**Recommended action.**
* Run this scorecard monthly and share it with each flagged seller, with a 60-day improvement plan.
* Contact the largest flagged sellers first, and lower the search ranking of sellers that do not improve.
* **Measure:** number of flagged sellers and their share of product revenue.

---

## 4. Promote installments on premium products

**Insight.** Items priced at R$150 or more are 20% of items sold but 56% of product revenue. They are reviewed
as well as cheaper items (4.05 compared with 4.04). Card orders paid in 10 or more installments are worth
R$412 on average, four times the R$101 of card orders paid at once. They are 7% of card orders, but 18% of
card-order revenue.

**Evidence.**
* [`29_price_segments.sql`](../sql/queries/29_price_segments.sql): items, revenue and reviews by price segment
* [`21_installments_vs_aov.sql`](../sql/queries/21_installments_vs_aov.sql): order value by installment plan
* [EDA chart 8](../notebooks/figures/08_installments.png)

**Recommended action.**
* Show the monthly price ("10x R$40") next to the full price on products above R$150.
* Run an A/B test before a full launch: expensive products also lead people to choose installments, so the
  data alone does not prove that installments raise spending.
* **Measure:** conversion rate and average order value of premium products in the test group.

---

## 5. Reduce the freight burden on small orders

**Insight.** For items under R$50, freight adds 47% to the price, compared with 9% for premium items. These
budget items are 35% of items sold but only 9% of product revenue. 90% of orders contain a single item. Distance
adds to the cost: average freight rises from R$12 under 100 km to R$36 beyond 2,000 km.

**Evidence.**
* [`29_price_segments.sql`](../sql/queries/29_price_segments.sql): freight as a share of price by segment
* [`12_aov_by_basket_size.sql`](../sql/queries/12_aov_by_basket_size.sql): orders with two items are worth R$211, compared with R$151 for one item
* [`28_freight_vs_distance.sql`](../sql/queries/28_freight_vs_distance.sql): freight and delivery time by distance

**Recommended action.**
* Test free or reduced freight above a minimum order value. R$150 is a sensible first level, because the
  median order is worth about R$105.
* Offer bundles of budget items from the same seller, so that one parcel carries several items.
* Rank nearby sellers higher in search results for low-priced products.
* **Measure:** share of orders with two or more items (now 10%), and profit per order after the freight subsidy.
