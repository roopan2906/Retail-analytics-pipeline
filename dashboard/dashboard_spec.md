# Power BI Dashboard: Build Guide

This guide builds a four-page Power BI report on top of the pipeline output. A `.pbix` file can
only be created in Power BI Desktop on Windows, so the repository contains this specification
instead.

* **Tested:** the CSV exports, the SQL views and every expected value in [section 7](#7-check-your-numbers).
* **Not tested:** the DAX and Power Query code has not been run in Power BI Desktop. Use section 7 to
  confirm each measure as you build.
* **Previews:** the images in [`screenshots/`](screenshots) show the target layout. They are drawn with
  Python from the same data, and are not Power BI screenshots.

| Page | Question it answers |
|---|---|
| 1. Executive Overview | How is the business doing? |
| 2. Sales & Products | What sells, who sells it and where? |
| 3. Customers | Who buys, and do they come back? |
| 4. Operations | Do we deliver on time, and how do people pay? |

**Contents:** [Import](#1-import-the-data) · [Model](#2-build-the-model) ·
[Calculated columns](#3-add-calculated-columns) · [Measures](#4-add-the-measures) ·
[Pages](#5-build-the-pages) · [Slicers](#6-add-the-slicers) · [Check](#7-check-your-numbers) ·
[Publish](#8-finish-and-publish)

---

## 1. Import the data

1. Run `python etl/run_etl.py`. It writes the CSV files to `data/processed`.
2. In Power BI Desktop, open **Home > Transform data**.
3. Choose **Manage Parameters > New Parameter**. Name it `DataFolder`, set the type to *Text*, and enter
   the full path of the folder without a final backslash, for example
   `C:\projects\Retail-analytics-pipeline\data\processed`.
4. Choose **New Source > Blank Query**, open the **Advanced Editor**, paste the function below and name
   the query `LoadCsv`.

```powerquery
(fileName as text, columnTypes as list) as table =>
let
    Source = Csv.Document(
        File.Contents(DataFolder & "\" & fileName),
        [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Selected = Table.SelectColumns(Headers, List.Transform(columnTypes, each _{0})),
    Blanks = Table.ReplaceValue(Selected, "", null, Replacer.ReplaceValue, Table.ColumnNames(Selected)),
    Typed = Table.TransformColumnTypes(Blanks, columnTypes, "en-US")
in
    Typed
```

5. Add one blank query for each table below, using the exact query name in the heading.

**`orders`** (from the `dashboard_orders` view: one row per order)

```powerquery
LoadCsv("dashboard_orders.csv", {
    {"order_id", type text}, {"customer_unique_id", type text}, {"customer_city", type text},
    {"customer_state", type text}, {"order_status", type text}, {"is_net_sale", Int64.Type},
    {"purchase_date", type date}, {"revenue", Currency.Type}, {"main_payment_type", type text},
    {"delivery_time_days", type number}, {"dispatch_days", type number}, {"transit_days", type number},
    {"delay_days", Int64.Type}, {"is_late", Int64.Type}, {"review_score", Int64.Type},
    {"review_bucket", type text}, {"customer_order_number", Int64.Type}, {"cohort_month", type text},
    {"months_since_first_order", Int64.Type}
})
```

**`order_items`**

```powerquery
LoadCsv("order_items.csv", {
    {"order_id", type text}, {"order_item_id", Int64.Type}, {"product_id", type text},
    {"seller_id", type text}, {"price", Currency.Type}, {"freight_value", Currency.Type},
    {"distance_km", type number}
})
```

**`order_payments`**

```powerquery
LoadCsv("order_payments.csv", {
    {"order_id", type text}, {"payment_sequential", Int64.Type}, {"payment_type", type text},
    {"payment_installments", Int64.Type}, {"payment_value", Currency.Type}
})
```

**`products`**

```powerquery
LoadCsv("products.csv", {{"product_id", type text}, {"product_category", type text}})
```

**`sellers`**

```powerquery
LoadCsv("sellers.csv", {
    {"seller_id", type text}, {"seller_city", type text}, {"seller_state", type text}
})
```

**`customer_rfm`** (from the `customer_rfm` view: one row per person)

```powerquery
LoadCsv("customer_rfm.csv", {
    {"customer_unique_id", type text}, {"recency_days", Int64.Type}, {"frequency", Int64.Type},
    {"monetary", Currency.Type}, {"r_score", Int64.Type}, {"f_score", Int64.Type},
    {"m_score", Int64.Type}, {"segment", type text}
})
```

6. Choose **Close & Apply**.

> **PostgreSQL instead of CSV:** if you loaded PostgreSQL, use **Get data > PostgreSQL database** and
> select the same six objects. Rename `dashboard_orders` to `orders` and change `purchase_date` to *Date*.

---

## 2. Build the model

### 2.1 Date table

Choose **Modeling > New table**:

```dax
dim_date =
ADDCOLUMNS (
    CALENDAR ( DATE ( 2016, 1, 1 ), DATE ( 2018, 12, 31 ) ),
    "Year", YEAR ( [Date] ),
    "Month Number", MONTH ( [Date] ),
    "Month", FORMAT ( [Date], "mmm", "en-US" ),
    "Year Month", FORMAT ( [Date], "yyyy-MM", "en-US" )
)
```

Then select the table and choose **Mark as date table**, using `Date`. Select the `Month` column and set
**Sort by column** to `Month Number`.

### 2.2 State table

Two-letter state codes are ambiguous on a world map (`AL` is also Alabama), so this table provides names
and coordinates. The coordinates are the median ZIP code location of each state in the warehouse.

```dax
dim_state =
DATATABLE (
    "state", STRING, "state_name", STRING, "region", STRING, "latitude", DOUBLE, "longitude", DOUBLE,
    {
        { "AC", "Acre", "North", -9.96, -67.84 },
        { "AL", "Alagoas", "Northeast", -9.60, -36.16 },
        { "AM", "Amazonas", "North", -3.10, -60.02 },
        { "AP", "Amapá", "North", 0.03, -51.14 },
        { "BA", "Bahia", "Northeast", -12.93, -38.99 },
        { "CE", "Ceará", "Northeast", -3.84, -38.67 },
        { "DF", "Distrito Federal", "Central-West", -15.81, -47.92 },
        { "ES", "Espírito Santo", "Southeast", -20.30, -40.39 },
        { "GO", "Goiás", "Central-West", -16.67, -49.26 },
        { "MA", "Maranhão", "Northeast", -3.66, -44.45 },
        { "MG", "Minas Gerais", "Southeast", -19.90, -43.99 },
        { "MS", "Mato Grosso do Sul", "Central-West", -20.54, -54.64 },
        { "MT", "Mato Grosso", "Central-West", -15.58, -56.04 },
        { "PA", "Pará", "North", -1.53, -48.48 },
        { "PB", "Paraíba", "Northeast", -7.13, -35.90 },
        { "PE", "Pernambuco", "Northeast", -8.09, -35.04 },
        { "PI", "Piauí", "Northeast", -5.85, -42.58 },
        { "PR", "Paraná", "South", -24.96, -51.24 },
        { "RJ", "Rio de Janeiro", "Southeast", -22.78, -43.29 },
        { "RN", "Rio Grande do Norte", "Northeast", -5.86, -35.82 },
        { "RO", "Rondônia", "North", -10.84, -62.47 },
        { "RR", "Roraima", "North", 2.82, -60.70 },
        { "RS", "Rio Grande do Sul", "South", -29.67, -51.71 },
        { "SC", "Santa Catarina", "South", -27.07, -49.36 },
        { "SE", "Sergipe", "Northeast", -10.89, -37.09 },
        { "SP", "São Paulo", "Southeast", -23.53, -46.68 },
        { "TO", "Tocantins", "North", -9.89, -48.32 }
    }
)
```

Set the data category of `latitude` and `longitude` under **Column tools**, and set both to *Don't
summarize*.

### 2.3 Relationships

Open **Model view** and delete any relationship that Power BI created on its own. Then create these seven:

| From (one side) | To (many side) | Cross-filter |
|---|---|---|
| `dim_date[Date]` | `orders[purchase_date]` | Single |
| `dim_state[state]` | `orders[customer_state]` | Single |
| `customer_rfm[customer_unique_id]` | `orders[customer_unique_id]` | Single |
| `orders[order_id]` | `order_items[order_id]` | **Both** |
| `orders[order_id]` | `order_payments[order_id]` | Single |
| `products[product_id]` | `order_items[product_id]` | Single |
| `sellers[seller_id]` | `order_items[seller_id]` | Single |

```mermaid
erDiagram
    dim_date ||--o{ orders : "purchase_date"
    dim_state ||--o{ orders : "customer_state"
    customer_rfm ||--o{ orders : "customer_unique_id"
    orders ||--o{ order_items : "order_id (both directions)"
    orders ||--o{ order_payments : "order_id"
    products ||--o{ order_items : "product_id"
    sellers ||--o{ order_items : "seller_id"
```

The two-way filter between `orders` and `order_items` lets a category or seller filter the order-level
measures. With a category selected, *Net Revenue* therefore means "value of all orders that contain this
category". Use *Product Revenue* to compare categories.

---

## 3. Add calculated columns

Select the table named before the bracket, then choose **New column**.

**`sellers`**

```dax
seller_label = LEFT ( sellers[seller_id], 8 ) & " (" & sellers[seller_state] & ")"
```

**`order_items`**

```dax
price_segment =
SWITCH (
    TRUE (),
    order_items[price] < 50, "1. Budget (under R$50)",
    order_items[price] < 150, "2. Mid-range (R$50-149.99)",
    "3. Premium (R$150+)"
)
```

**`orders`**

```dax
arrival =
SWITCH (
    TRUE (),
    ISBLANK ( orders[delay_days] ), BLANK (),
    orders[delay_days] <= -8, "1. 8+ days early",
    orders[delay_days] <= -1, "2. 1-7 days early",
    orders[delay_days] = 0, "3. On the day",
    orders[delay_days] <= 3, "4. 1-3 days late",
    orders[delay_days] <= 7, "5. 4-7 days late",
    "6. 8+ days late"
)
```

---

## 4. Add the measures

Create an empty table with **Home > Enter data**, name it `_Measures`, and add every measure to it.

**Rule for revenue:** net measures leave out canceled and unavailable orders (`is_net_sale = 0`).
`KEEPFILTERS` makes sure that a filter chosen by the user is never replaced.

### 4.1 Sales

```dax
Net Revenue =
CALCULATE ( SUM ( orders[revenue] ), KEEPFILTERS ( orders[is_net_sale] = 1 ) )
```

```dax
Gross Payments = SUM ( orders[revenue] )
```

```dax
Total Orders =
CALCULATE ( COUNTROWS ( orders ), KEEPFILTERS ( orders[is_net_sale] = 1 ) )
```

```dax
Average Order Value =
CALCULATE ( AVERAGE ( orders[revenue] ), KEEPFILTERS ( orders[is_net_sale] = 1 ) )
```

```dax
Net Revenue Last Year =
CALCULATE ( [Net Revenue], SAMEPERIODLASTYEAR ( dim_date[Date] ) )
```

```dax
Revenue YoY % =
DIVIDE ( [Net Revenue] - [Net Revenue Last Year], [Net Revenue Last Year] )
```

```dax
Net Revenue Last Month =
CALCULATE ( [Net Revenue], DATEADD ( dim_date[Date], -1, MONTH ) )
```

```dax
Revenue MoM % =
DIVIDE ( [Net Revenue] - [Net Revenue Last Month], [Net Revenue Last Month] )
```

### 4.2 Products and sellers

```dax
Product Revenue =
CALCULATE ( SUM ( order_items[price] ), KEEPFILTERS ( orders[is_net_sale] = 1 ) )
```

```dax
Product Revenue Share % =
DIVIDE ( [Product Revenue], CALCULATE ( [Product Revenue], ALLSELECTED ( products ) ) )
```

```dax
Items Sold =
CALCULATE ( COUNTROWS ( order_items ), KEEPFILTERS ( orders[is_net_sale] = 1 ) )
```

```dax
Items Share % =
DIVIDE ( [Items Sold], CALCULATE ( [Items Sold], ALLSELECTED ( order_items[price_segment] ) ) )
```

```dax
Segment Revenue Share % =
DIVIDE (
    [Product Revenue],
    CALCULATE ( [Product Revenue], ALLSELECTED ( order_items[price_segment] ) )
)
```

```dax
Freight Cost =
CALCULATE ( SUM ( order_items[freight_value] ), KEEPFILTERS ( orders[is_net_sale] = 1 ) )
```

```dax
Freight % of Price = DIVIDE ( [Freight Cost], [Product Revenue] )
```

### 4.3 Customers

```dax
Customers =
CALCULATE (
    DISTINCTCOUNT ( orders[customer_unique_id] ),
    KEEPFILTERS ( orders[is_net_sale] = 1 )
)
```

```dax
Revenue per Customer = DIVIDE ( [Net Revenue], [Customers] )
```

```dax
Repeat Customer % =
DIVIDE (
    CALCULATE ( [Customers], KEEPFILTERS ( customer_rfm[frequency] >= 2 ) ),
    [Customers]
)
```

```dax
Repeat Customer Revenue % =
DIVIDE (
    CALCULATE ( [Net Revenue], KEEPFILTERS ( customer_rfm[frequency] >= 2 ) ),
    [Net Revenue]
)
```

```dax
New Customer Orders =
CALCULATE ( [Total Orders], KEEPFILTERS ( orders[customer_order_number] = 1 ) )
```

```dax
Returning Orders =
CALCULATE ( [Total Orders], KEEPFILTERS ( orders[customer_order_number] > 1 ) )
```

```dax
Returning Order % = DIVIDE ( [Returning Orders], [Total Orders] )
```

```dax
Cohort Size =
CALCULATE ( [Customers], orders[months_since_first_order] = 0 )
```

```dax
Retention % = DIVIDE ( [Customers], [Cohort Size] )
```

`Cohort Size` deliberately has no `KEEPFILTERS`: it must replace the month selected by the matrix column,
so that every month is divided by the size of the original cohort.

### 4.4 Operations

```dax
Late % = AVERAGE ( orders[is_late] )
```

```dax
On-Time % =
VAR LateRate = [Late %]
RETURN
    IF ( NOT ISBLANK ( LateRate ), 1 - LateRate )
```

```dax
Late Orders = SUM ( orders[is_late] )
```

```dax
Delivered Orders = COUNT ( orders[is_late] )
```

```dax
Average Delivery Days = AVERAGE ( orders[delivery_time_days] )
```

```dax
Average Dispatch Days = AVERAGE ( orders[dispatch_days] )
```

```dax
Average Transit Days = AVERAGE ( orders[transit_days] )
```

```dax
Average Review Score =
CALCULATE ( AVERAGE ( orders[review_score] ), KEEPFILTERS ( orders[is_net_sale] = 1 ) )
```

```dax
Negative Review % =
CALCULATE (
    DIVIDE (
        CALCULATE ( COUNT ( orders[review_score] ), KEEPFILTERS ( orders[review_bucket] = "negative" ) ),
        COUNT ( orders[review_score] )
    ),
    KEEPFILTERS ( orders[is_net_sale] = 1 )
)
```

```dax
Payment Value =
CALCULATE ( SUM ( order_payments[payment_value] ), KEEPFILTERS ( orders[is_net_sale] = 1 ) )
```

```dax
Failed Order % =
DIVIDE (
    CALCULATE ( COUNTROWS ( orders ), KEEPFILTERS ( orders[is_net_sale] = 0 ) ),
    COUNTROWS ( orders )
)
```

### 4.5 Color rule

```dax
Late Color =
VAR AverageLateRate = CALCULATE ( [Late %], ALLSELECTED ( dim_state ) )
RETURN
    IF ( [Late %] > 2 * AverageLateRate, "#E07A3F", "#3A7CA5" )
```

### Formats

| Format | Measures |
|---|---|
| Currency R$, 2 decimals (*Portuguese (Brazil)*) | Net Revenue, Gross Payments, Average Order Value, Net Revenue Last Year, Net Revenue Last Month, Product Revenue, Freight Cost, Revenue per Customer, Payment Value |
| Percentage, 1 decimal | All measures ending in `%`, except *Retention %* and *Failed Order %* (2 decimals) |
| Decimal, 2 decimals | Average Review Score, Average Delivery Days, Average Dispatch Days, Average Transit Days |
| Whole number with separator | Total Orders, Items Sold, Customers, New Customer Orders, Returning Orders, Cohort Size, Late Orders, Delivered Orders |

---

## 5. Build the pages

**Set up the canvas once:** keep the 16:9 page size, import [`retail_theme.json`](retail_theme.json) with
**View > Themes > Browse for themes**, set the page background to `#F2F5F8`, and add a `#1F3A5F` rectangle
with the page title at the top.

**Full months only:** visuals marked **(M)** need a visual-level filter on `dim_date[Date]`: *on or after
1/1/2017* and *before 9/1/2018*. The months outside this range hold only partial data.

### Page 1: Executive Overview

![Page 1 preview](screenshots/page_1_executive_overview.png)

| Visual | Fields | Settings |
|---|---|---|
| 5 cards | Net Revenue, Total Orders, Average Order Value, On-Time %, Average Review Score | One card each |
| Line chart (M) | X: `dim_date[Year Month]`; Y: Net Revenue | Tooltips: Total Orders, Revenue MoM % |
| Clustered column chart (M) | X: `dim_date[Month]`; Y: Net Revenue; Legend: `dim_date[Year]` | Tooltip: Revenue YoY %. Filter `Month Number` to 1-8 |
| Bar chart | Y: `dim_state[state]`; X: Net Revenue | Top N filter: 7 by Net Revenue |

### Page 2: Sales & Products

![Page 2 preview](screenshots/page_2_sales_and_products.png)

| Visual | Fields | Settings |
|---|---|---|
| Bar chart | Y: `products[product_category]`; X: Product Revenue | Top N: 10. Tooltips: Product Revenue Share %, Items Sold |
| Bar chart | Y: `sellers[seller_label]`; X: Product Revenue | Top N: 10. Tooltips: Average Review Score, Late % |
| Map (Azure Maps, or the classic Map visual in older versions) | Latitude and Longitude from `dim_state`; Size: Net Revenue | Tooltips: `state_name`, Total Orders, Average Order Value |
| Clustered bar chart | Y: `order_items[price_segment]`; X: Items Share %, Segment Revenue Share % | Tooltip: Freight % of Price |

### Page 3: Customers

![Page 3 preview](screenshots/page_3_customers.png)

| Visual | Fields | Settings |
|---|---|---|
| 4 cards | Customers, Repeat Customer %, Repeat Customer Revenue %, Revenue per Customer | One card each |
| Bar chart | Y: `customer_rfm[segment]`; X: Net Revenue | Tooltip: Customers. Exclude the blank segment |
| Stacked column chart (M) | X: `dim_date[Year Month]`; Y: New Customer Orders, Returning Orders | Tooltip: Returning Order % |
| Matrix (M) | Rows: `orders[cohort_month]`; Columns: `orders[months_since_first_order]`; Values: Retention % | Filter the columns to 1-12. Turn off totals. Add a background color scale from `#FFFFFF` to `#1F3A5F` |

Two things to know about this page:

* RFM segments are calculated by the pipeline for the whole dataset. Slicers change how many customers are
  counted in a segment, but not which segment a customer belongs to.
* The matrix needs each cohort's first month. Select the date slicer, choose **Format > Edit interactions**
  and set the matrix to *None*.

### Page 4: Operations

![Page 4 preview](screenshots/page_4_operations.png)

| Visual | Fields | Settings |
|---|---|---|
| 4 cards | On-Time %, Average Delivery Days, Late Orders, Failed Order % | One card each |
| Column chart | X: `dim_state[state]`; Y: Late % | Filter: Delivered Orders at least 300. Column color: *Field value*, Late Color. Add an average line. Tooltips: Late Orders, Average Transit Days |
| Donut chart | Legend: `order_payments[payment_type]`; Values: Payment Value | Labels: category and percentage |
| Line chart (M) | X: `dim_date[Year Month]`; Y: Late % | Tooltip: Total Orders |
| Column chart | X: `orders[arrival]`; Y: Average Review Score | Exclude the blank value. Y-axis from 0 to 5 |

---

## 6. Add the slicers

Place these four slicers below the title of page 1. Copy them to the other pages and choose **Sync** when
Power BI asks.

| Slicer | Field | Style |
|---|---|---|
| Date range | `dim_date[Date]` | Between, from 2016-09-04 to 2018-10-17 |
| State | `dim_state[state_name]` | Dropdown, multi-select, search on |
| Category | `products[product_category]` | Dropdown, multi-select, search on |
| Payment method | `orders[main_payment_type]` | Dropdown, multi-select |

The payment slicer uses the method that covers the largest part of each order. An order paid with a card
and a voucher is therefore counted once.

---

## 7. Check your numbers

Clear all slicers and compare each measure with the value below. The values come from the SQL queries. The
same logic was also recalculated from the exported CSVs, and both agree.

| Measure | Expected value | Source query |
|---|---:|---|
| Gross Payments | R$ 16,008,872.12 | `03_executive_kpis` |
| Net Revenue | R$ 15,739,137.01 | `03_executive_kpis` |
| Total Orders | 98,207 | `03_executive_kpis` |
| Customers | 94,990 | `03_executive_kpis` |
| Average Order Value | R$ 160.27 | `03_executive_kpis` |
| On-Time % | 93.2% | `03_executive_kpis` |
| Average Delivery Days | 12.56 | `03_executive_kpis` |
| Average Review Score | 4.12 | `03_executive_kpis` |
| Product Revenue | R$ 13,494,400.74 | `10_category_pareto` (sum) |
| Product Revenue Share %, `health_beauty` | 9.3% | `07_top_categories_by_revenue` |
| Repeat Customer % | 3.0% | `14_repeat_purchase_behavior` |
| Repeat Customer Revenue % | 5.7% | `14_repeat_purchase_behavior` |
| Late Orders | 6,534 | `17_delivery_by_state` |
| Failed Order % | 1.24% | `26_order_status_breakdown` |
| Payment Value, `credit_card` | R$ 12,350,042.56 | `20_payment_mix` |
| Customers, segment `Champions` | 1,237 | `16_rfm_segmentation` |
| Net Revenue, November 2017 | R$ 1,172,639.23 | `01_revenue_trends` |
| Revenue YoY %, August 2018 | 50.6% | `04_yoy_growth` |
| Retention %, cohort 2017-10, month 1 | 0.71% | `13_cohort_retention` |

One difference is expected. The SQL cohort table shows `0.00` when nobody from a cohort ordered in a month,
while the Power BI matrix leaves that cell empty.

**If a number is wrong,** check these first:

* **Revenue is about R$0.27M too high:** the `is_net_sale` filter is missing.
* **Revenue is far too high or empty:** check the cardinality and direction of the relationships.
* **Prices are 100 times too large:** the `"en-US"` locale is missing in `LoadCsv`.
* **Year-over-year is empty:** `dim_date` is not marked as a date table.

---

## 8. Finish and publish

1. Save the report as `dashboard/retail_dashboard.pbix`.
2. Export each page (**File > Export > Export to PDF**, or take a screenshot) and replace the four previews
   in `dashboard/screenshots`, keeping the file names. The README then shows your real dashboard.
3. Choose **Publish** to share it in the Power BI Service.
