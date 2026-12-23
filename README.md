# Retail Analytics Pipeline

**An end-to-end analytics project that turns 100,000 real e-commerce orders into a tested SQL warehouse, 30
business queries, a Power BI dashboard design and five recommendations. One command runs it all.**

![Python](https://img.shields.io/badge/Python-3.11%2B-3776AB?logo=python&logoColor=white)
![pandas](https://img.shields.io/badge/pandas-2.3-150458?logo=pandas&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-12%2B-4169E1?logo=postgresql&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-default-003B57?logo=sqlite&logoColor=white)
![Power BI](https://img.shields.io/badge/Power_BI-build_guide-F2C811)
![Jupyter](https://img.shields.io/badge/Jupyter-EDA-F37626?logo=jupyter&logoColor=white)

![Executive overview page](dashboard/screenshots/page_1_executive_overview.png)

*Dashboard preview rendered with Python from the warehouse. [About the previews](#dashboard)*

## Key results

| Metric | Result |
|---|---|
| **Net revenue** | R$ 15.74M (R$ 16.01M before canceled and unavailable orders) |
| **Orders and customers** | 98,207 orders from 94,990 customers |
| **Average order value** | R$ 160.27 (the median is about R$ 105) |
| **Top category** | Health and beauty: R$ 1.26M, 9.3% of product revenue |
| **On-time delivery** | 93.2%, with an average review score of 4.12 out of 5 |
| **Biggest risk** | 97% of customers ordered only once |

**The main finding:** late deliveries are only 6.8% of the total, but they account for 32% of negative reviews.
Parcels that miss the promised date by more than a week score 1.70 out of 5, compared with 4.3 for early ones.

## Architecture

```mermaid
flowchart LR
    A["Raw data<br/>9 Olist CSVs"] --> B["Extract<br/>download and verify"]
    B --> C["Transform<br/>clean and add features"]
    C --> D[("SQL warehouse<br/>8 tables, 2 views")]
    D --> E["30 SQL queries"]
    C --> F["EDA notebook<br/>14 charts"]
    D --> G["Power BI dashboard<br/>4 pages"]
    E --> H["5 business<br/>recommendations"]
    F --> H
```

## How to run

You need Python 3.11 or newer. There is no database to install and no Kaggle account to create.

```bash
git clone https://github.com/roopan2906/Retail-analytics-pipeline.git
cd Retail-analytics-pipeline
python -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt
python etl/run_etl.py
```

The first run downloads the raw data (about 45 MB) and usually takes under a minute, depending on your
connection. It then cleans the data, builds `data/warehouse.db`, runs all 30 queries and prints this summary:

```text
table                rows in    rows out     removed
----------------------------------------------------
geolocation        1,000,163      19,010     981,153
customers             99,441      99,441           0
sellers                3,095       3,095           0
products              32,951      32,951           0
orders                99,441      99,441           0
order_items          112,650     112,650           0
order_payments       103,886     103,883           3
order_reviews         99,224      98,673         551
```

<details>
<summary><b>Use PostgreSQL instead of SQLite</b></summary>

Create an empty database and pass its URL. The same schema and queries run on both systems.

```bash
python etl/run_etl.py --database-url postgresql://user:password@localhost:5432/olist
```

You can also set the `DATABASE_URL` environment variable. The pipeline drops and recreates its own tables, so
do not point it at a database that already uses these table names.

</details>

<details>
<summary><b>Run single steps</b></summary>

```bash
python etl/run_queries.py               # run the SQL queries again
python dashboard/render_previews.py     # redraw the dashboard previews
jupyter notebook notebooks/eda.ipynb    # open the EDA notebook
```

</details>

## Dataset

The [Olist Brazilian E-commerce dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) holds
real, anonymized orders from September 2016 to October 2018.

| File | Rows | Content |
|---|---:|---|
| `olist_orders_dataset` | 99,441 | Order status and timestamps |
| `olist_order_items_dataset` | 112,650 | Products, sellers, prices and freight |
| `olist_order_payments_dataset` | 103,886 | Payment methods and installments |
| `olist_order_reviews_dataset` | 99,224 | Review scores and comments |
| `olist_customers_dataset` | 99,441 | Customer IDs and locations |
| `olist_products_dataset` | 32,951 | Categories, weight and size |
| `olist_sellers_dataset` | 3,095 | Seller locations |
| `olist_geolocation_dataset` | 1,000,163 | Coordinates by ZIP code prefix |
| `product_category_name_translation` | 71 | Category names in English |

**Where the files come from:** the pipeline downloads the unmodified files from public GitHub mirrors, so you do not
need a Kaggle account. It checks each file against a pinned SHA-256 hash. You can also place the Kaggle CSVs in
`data/raw` yourself, and the pipeline will use them. The raw and processed files are too large for Git, so
they are created on your machine.

## Data cleaning decisions

| Problem in the raw data | What the pipeline does |
|---|---|
| Promised delivery dates are stored as midnight, so comparing timestamps marks 8.1% of orders as late | Compares calendar days, which gives 6.8% |
| `customer_id` changes with every order | Uses `customer_unique_id` for all retention metrics |
| 551 repeat reviews would duplicate revenue in joins | Keeps the latest review for each order |
| One million GPS points, some of them outside Brazil | Removes outliers and keeps the median location for each ZIP code |
| ZIP codes with leading zeros | Reads them as text |
| 35 sellers have a state that contradicts their ZIP code | Takes the state from the ZIP code |
| City names with typos, e-mail addresses or numbers | Replaces them with the main city of the ZIP code |
| 610 products without a category, 2 categories without a translation, 5 misspelled names | Labels them `unknown`, adds the translations and fixes the spelling |
| Products with a missing or zero weight or size | Fills them with the median of the category |
| Orders that were never delivered | Leaves the delivery fields empty instead of guessing |

Each rule is documented in [`etl/transform.py`](etl/transform.py).

**Engineered features:** `delivery_time_days`, `dispatch_days`, `transit_days`, `delay_days`, `is_late`, `revenue`,
`order_year_month`, `recency_days`, `review_bucket` and `distance_km`.

**Built-in checks:** the load stage compares every row count with the source and confirms that order revenue adds
up to total payments (R$ 16,008,872.12). The run stops if either check fails. Primary keys, foreign keys and
value checks in [`sql/schema.sql`](sql/schema.sql) reject invalid rows.

## SQL analysis

The [30 queries](sql/queries) use CTEs, window functions, subqueries and joins. Each one starts with its purpose and
business question. They return the same results on PostgreSQL 16 and SQLite.

| Area | Queries |
|---|---|
| Revenue and growth | [01](sql/queries/01_revenue_trends.sql) trends · [03](sql/queries/03_executive_kpis.sql) KPIs · [04](sql/queries/04_yoy_growth.sql) year over year · [05](sql/queries/05_revenue_by_state.sql) states · [06](sql/queries/06_revenue_by_city.sql) cities |
| Products and sellers | [02](sql/queries/02_top_sellers.sql) top sellers · [07](sql/queries/07_top_categories_by_revenue.sql) and [08](sql/queries/08_top_categories_by_orders.sql) top categories · [09](sql/queries/09_top_products.sql) top products · [10](sql/queries/10_category_pareto.sql) Pareto · [29](sql/queries/29_price_segments.sql) price segments · [30](sql/queries/30_seller_risk_scorecard.sql) seller risk |
| Order value and payments | [11](sql/queries/11_aov_trend.sql) trend · [12](sql/queries/12_aov_by_basket_size.sql) basket size · [20](sql/queries/20_payment_mix.sql) payment mix · [21](sql/queries/21_installments_vs_aov.sql) installments |
| Customers | [13](sql/queries/13_cohort_retention.sql) cohorts · [14](sql/queries/14_repeat_purchase_behavior.sql) repeat purchases · [15](sql/queries/15_time_to_second_order.sql) time to second order · [16](sql/queries/16_rfm_segmentation.sql) RFM · [25](sql/queries/25_new_vs_returning.sql) new vs returning |
| Delivery | [17](sql/queries/17_delivery_by_state.sql) states · [18](sql/queries/18_delivery_trend.sql) trend · [19](sql/queries/19_late_delivery_root_cause.sql) root cause · [28](sql/queries/28_freight_vs_distance.sql) freight and distance |
| Satisfaction and failures | [22](sql/queries/22_reviews_by_delay.sql) reviews by delay · [23](sql/queries/23_review_delay_correlation.sql) correlation · [24](sql/queries/24_category_reviews.sql) categories · [26](sql/queries/26_order_status_breakdown.sql) order status · [27](sql/queries/27_failure_trend.sql) failure trend |

Results are saved as one table per query in [`sql/results`](sql/results), and together in
[`sql/analysis_results.csv`](sql/analysis_results.csv).

## Dashboard

[`dashboard_spec.md`](dashboard/dashboard_spec.md) explains how to build the four-page Power BI report step by step. It
includes the import code, the data model, every DAX measure and a table of expected values for checking them.

> **Status:** the repository does not contain a `.pbix` file, because Power BI Desktop is needed to create one. The
> images below are layout previews drawn with Python from the warehouse. The DAX has not been run in Power BI yet.

| | |
|---|---|
| **Sales & Products** ![Sales and products page](dashboard/screenshots/page_2_sales_and_products.png) | **Customers** ![Customers page](dashboard/screenshots/page_3_customers.png) |
| **Operations** ![Operations page](dashboard/screenshots/page_4_operations.png) | **Executive Overview** ![Executive overview page](dashboard/screenshots/page_1_executive_overview.png) |

## Exploratory analysis

The [EDA notebook](notebooks/eda.ipynb) contains 14 charts, each with a short interpretation. Four highlights:

| | |
|---|---|
| ![Monthly revenue](notebooks/figures/01_monthly_revenue.png) | ![Review score by delay](notebooks/figures/13_review_by_delay.png) |
| ![Late deliveries by state](notebooks/figures/11_late_by_state.png) | ![Order value by installments](notebooks/figures/08_installments.png) |

## Business recommendations

1. **Fix late deliveries at the carrier, starting with Rio de Janeiro.** Rio de Janeiro state has 23% of all
   late orders. In 72% of late orders nationwide, the seller had shipped on time.
2. **Win the second order within 30 days.** Half of all repeat customers come back in that window.
3. **Put weak sellers on an improvement plan.** 43 established sellers are at risk and hold 5.9% of product revenue.
4. **Promote installments on premium products.** Items from R$150 are 20% of sales volume but 56% of product revenue.
5. **Reduce the freight burden on small orders.** Freight adds 47% to the price of items under R$50.

The [full recommendations](insights/business_recommendations.md) include the evidence, the action and a target metric
for each one.

## Project structure

```text
Retail-analytics-pipeline/
├── etl/
│   ├── run_etl.py                  # runs the full pipeline
│   ├── extract.py                  # downloads, verifies and loads the raw CSVs
│   ├── transform.py                # cleaning rules and engineered features
│   ├── load.py                     # builds and checks the warehouse
│   ├── run_queries.py              # runs the queries and exports the results
│   └── config.py                   # paths and settings
├── sql/
│   ├── schema.sql                  # 8 tables and 2 views
│   ├── queries/                    # 30 numbered queries
│   ├── results/                    # one CSV per query
│   └── analysis_results.csv        # all results in one long table
├── notebooks/
│   ├── eda.ipynb                   # 14 interpreted charts
│   └── figures/                    # the charts as images
├── dashboard/
│   ├── dashboard_spec.md           # Power BI build guide with DAX
│   ├── retail_theme.json           # Power BI color theme
│   ├── render_previews.py          # draws the page previews
│   └── screenshots/                # the four page previews
├── insights/
│   └── business_recommendations.md
├── data/                           # filled by the pipeline, not stored in Git
└── requirements.txt
```

## Future improvements

- Build the `.pbix` file from the guide and replace the previews with real screenshots.
- Add unit tests for the transform rules, and run the pipeline in GitHub Actions.
- Load only new orders on each run, and schedule the pipeline with Airflow.
- Move the SQL into dbt models with built-in tests and documentation.
- Predict late deliveries at checkout from distance, state and seller history.
- Analyze the Portuguese review comments to find causes of bad reviews other than delay.

## Data license

Olist published the dataset on Kaggle under
[CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/), which does not allow commercial use.
