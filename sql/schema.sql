-- =============================================================================
-- Olist retail warehouse: 8 normalized tables and 2 analytical views.
--
-- Written in the SQL subset shared by PostgreSQL 12+ and SQLite 3.35+, so the same
-- file builds either database. Running it drops and recreates every object.
-- =============================================================================

DROP VIEW IF EXISTS dashboard_orders;
DROP VIEW IF EXISTS customer_rfm;
DROP TABLE IF EXISTS order_reviews;
DROP TABLE IF EXISTS order_payments;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS sellers;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS geolocation;

-- One row per 5-digit ZIP code prefix (median coordinates).
CREATE TABLE geolocation (
    zip_code_prefix CHAR(5)       PRIMARY KEY,
    lat             NUMERIC(9, 6) NOT NULL,
    lng             NUMERIC(9, 6) NOT NULL,
    city            VARCHAR(60)   NOT NULL,
    state           CHAR(2)       NOT NULL
);

-- One row per order-level customer record. customer_unique_id identifies the person.
-- The ZIP code has no foreign key: about 0.3% of ZIP codes have no reference data.
CREATE TABLE customers (
    customer_id              CHAR(32)    PRIMARY KEY,
    customer_unique_id       CHAR(32)    NOT NULL,
    customer_zip_code_prefix CHAR(5)     NOT NULL,
    customer_city            VARCHAR(60) NOT NULL,
    customer_state           CHAR(2)     NOT NULL
);

CREATE TABLE sellers (
    seller_id              CHAR(32)    PRIMARY KEY,
    seller_zip_code_prefix CHAR(5)     NOT NULL,
    seller_city            VARCHAR(60) NOT NULL,
    seller_state           CHAR(2)     NOT NULL
);

CREATE TABLE products (
    product_id                 CHAR(32)    PRIMARY KEY,
    product_category           VARCHAR(60) NOT NULL,
    product_name_length        INTEGER,
    product_description_length INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           INTEGER     NOT NULL,
    product_length_cm          INTEGER     NOT NULL,
    product_height_cm          INTEGER     NOT NULL,
    product_width_cm           INTEGER     NOT NULL
);

-- One row per order. Columns from order_year_month onwards are engineered by the ETL.
CREATE TABLE orders (
    order_id                      CHAR(32)       PRIMARY KEY,
    customer_id                   CHAR(32)       NOT NULL UNIQUE REFERENCES customers (customer_id),
    order_status                  VARCHAR(12)    NOT NULL CHECK (
        order_status IN ('created', 'approved', 'invoiced', 'processing',
                         'shipped', 'delivered', 'canceled', 'unavailable')
    ),
    order_purchase_timestamp      TIMESTAMP      NOT NULL,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP      NOT NULL,
    order_year_month              CHAR(7)        NOT NULL,
    revenue                       NUMERIC(10, 2) CHECK (revenue >= 0),
    delivery_time_days            NUMERIC(6, 2)  CHECK (delivery_time_days >= 0),
    dispatch_days                 NUMERIC(6, 2)  CHECK (dispatch_days >= 0),
    transit_days                  NUMERIC(6, 2)  CHECK (transit_days >= 0),
    delay_days                    INTEGER,
    is_late                       SMALLINT       CHECK (is_late IN (0, 1)),
    recency_days                  INTEGER        NOT NULL CHECK (recency_days >= 0)
);

CREATE TABLE order_items (
    order_id            CHAR(32)       NOT NULL REFERENCES orders (order_id),
    order_item_id       INTEGER        NOT NULL,
    product_id          CHAR(32)       NOT NULL REFERENCES products (product_id),
    seller_id           CHAR(32)       NOT NULL REFERENCES sellers (seller_id),
    shipping_limit_date TIMESTAMP      NOT NULL,
    price               NUMERIC(10, 2) NOT NULL CHECK (price > 0),
    freight_value       NUMERIC(10, 2) NOT NULL CHECK (freight_value >= 0),
    distance_km         NUMERIC(7, 1)  CHECK (distance_km >= 0),
    PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE order_payments (
    order_id             CHAR(32)       NOT NULL REFERENCES orders (order_id),
    payment_sequential   INTEGER        NOT NULL,
    payment_type         VARCHAR(12)    NOT NULL CHECK (
        payment_type IN ('credit_card', 'boleto', 'voucher', 'debit_card')
    ),
    payment_installments INTEGER        NOT NULL CHECK (payment_installments >= 1),
    payment_value        NUMERIC(10, 2) NOT NULL CHECK (payment_value >= 0),
    PRIMARY KEY (order_id, payment_sequential)
);

-- At most one review per order: the ETL keeps the most recent one. The same review_id
-- can cover several orders, so order_id is the key.
CREATE TABLE order_reviews (
    review_id               CHAR(32)    NOT NULL,
    order_id                CHAR(32)    PRIMARY KEY REFERENCES orders (order_id),
    review_score            SMALLINT    NOT NULL CHECK (review_score BETWEEN 1 AND 5),
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TIMESTAMP   NOT NULL,
    review_answer_timestamp TIMESTAMP   NOT NULL,
    review_bucket           VARCHAR(8)  NOT NULL CHECK (
        review_bucket IN ('negative', 'neutral', 'positive')
    )
);

CREATE INDEX idx_customers_unique_id ON customers (customer_unique_id);
CREATE INDEX idx_customers_state ON customers (customer_state);
CREATE INDEX idx_orders_year_month ON orders (order_year_month);
CREATE INDEX idx_order_items_product ON order_items (product_id);
CREATE INDEX idx_order_items_seller ON order_items (seller_id);

-- -----------------------------------------------------------------------------
-- customer_rfm: one row per person with RFM scores and a segment.
--   Recency and monetary use quintiles (5 = best).
--   Frequency uses fixed bands (1 order, 2 orders, 3+ orders), because about 97% of
--   customers order once and quintiles would split identical customers at random.
-- -----------------------------------------------------------------------------
CREATE VIEW customer_rfm AS
WITH customer_totals AS (
    SELECT
        c.customer_unique_id,
        MIN(o.recency_days)          AS recency_days,
        COUNT(*)                     AS frequency,
        COALESCE(SUM(o.revenue), 0)  AS monetary
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
),
scored AS (
    SELECT
        customer_unique_id,
        recency_days,
        frequency,
        monetary,
        NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,
        CASE WHEN frequency >= 3 THEN 3 ELSE frequency END             AS f_score,
        NTILE(5) OVER (ORDER BY monetary, customer_unique_id)          AS m_score
    FROM customer_totals
)
SELECT
    customer_unique_id,
    recency_days,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    CASE
        WHEN f_score >= 2 AND r_score >= 4 THEN 'Champions'
        WHEN f_score >= 2 AND r_score = 3 THEN 'Loyal'
        WHEN f_score >= 2 THEN 'At-Risk Repeat'
        WHEN r_score >= 4 AND m_score >= 4 THEN 'New High-Value'
        WHEN r_score >= 4 THEN 'New Low-Value'
        WHEN r_score = 3 THEN 'Cooling One-Time'
        WHEN m_score >= 4 THEN 'Lapsed High-Value'
        ELSE 'Lapsed Low-Value'
    END AS segment
FROM scored;

-- -----------------------------------------------------------------------------
-- dashboard_orders: one row per order with every order-level field Power BI needs.
--   Row-by-row logic lives here, where it is tested, so that DAX only aggregates.
--   Cohort fields and customer_order_number are NULL for canceled and unavailable orders.
-- -----------------------------------------------------------------------------
CREATE VIEW dashboard_orders AS
WITH payment_methods AS (
    SELECT
        order_id,
        payment_type,
        ROW_NUMBER() OVER (
            PARTITION BY order_id ORDER BY SUM(payment_value) DESC, payment_type
        ) AS method_rank
    FROM order_payments
    GROUP BY order_id, payment_type
),
customer_sequence AS (
    SELECT
        o.order_id,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id ORDER BY o.order_purchase_timestamp, o.order_id
        ) AS customer_order_number,
        MIN(o.order_year_month) OVER (PARTITION BY c.customer_unique_id) AS cohort_month
    FROM orders AS o
    INNER JOIN customers AS c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
)
SELECT
    o.order_id,
    c.customer_unique_id,
    c.customer_city,
    c.customer_state,
    o.order_status,
    CASE WHEN o.order_status IN ('canceled', 'unavailable') THEN 0 ELSE 1 END AS is_net_sale,
    SUBSTR(CAST(o.order_purchase_timestamp AS VARCHAR(19)), 1, 10)            AS purchase_date,
    o.order_year_month,
    o.revenue,
    pm.payment_type                                                           AS main_payment_type,
    o.delivery_time_days,
    o.dispatch_days,
    o.transit_days,
    o.delay_days,
    o.is_late,
    r.review_score,
    r.review_bucket,
    cs.customer_order_number,
    cs.cohort_month,
    (CAST(SUBSTR(o.order_year_month, 1, 4) AS INTEGER)
        - CAST(SUBSTR(cs.cohort_month, 1, 4) AS INTEGER)) * 12
        + CAST(SUBSTR(o.order_year_month, 6, 2) AS INTEGER)
        - CAST(SUBSTR(cs.cohort_month, 6, 2) AS INTEGER)                      AS months_since_first_order
FROM orders AS o
INNER JOIN customers AS c ON c.customer_id = o.customer_id
LEFT JOIN payment_methods AS pm ON pm.order_id = o.order_id AND pm.method_rank = 1
LEFT JOIN customer_sequence AS cs ON cs.order_id = o.order_id
LEFT JOIN order_reviews AS r ON r.order_id = o.order_id;
