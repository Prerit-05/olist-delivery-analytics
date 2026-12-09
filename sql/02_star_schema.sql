CREATE SCHEMA IF NOT EXISTS mart;

DROP TABLE IF EXISTS mart.dim_customers CASCADE;
CREATE TABLE mart.dim_customers AS
SELECT customer_id, customer_unique_id, city, state
FROM staging.customers;
ALTER TABLE mart.dim_customers ADD PRIMARY KEY (customer_id);

DROP TABLE IF EXISTS mart.dim_products CASCADE;
CREATE TABLE mart.dim_products AS
SELECT product_id, category, weight_g
FROM staging.products;
ALTER TABLE mart.dim_products ADD PRIMARY KEY (product_id);

DROP TABLE IF EXISTS mart.dim_date CASCADE;
CREATE TABLE mart.dim_date AS
SELECT
    d::date                         AS date_key,
    EXTRACT(year FROM d)::int       AS year,
    EXTRACT(quarter FROM d)::int    AS quarter,
    EXTRACT(month FROM d)::int      AS month,
    TO_CHAR(d, 'Mon')               AS month_name,
    EXTRACT(isodow FROM d)::int     AS day_of_week
FROM generate_series('2016-01-01'::date, '2018-12-31'::date, interval '1 day') d;
ALTER TABLE mart.dim_date ADD PRIMARY KEY (date_key);

DROP TABLE IF EXISTS mart.fct_order_items CASCADE;
CREATE TABLE mart.fct_order_items AS
SELECT
    oi.order_id,
    oi.item_number,
    oi.product_id,
    oi.seller_id,
    o.customer_id,
    o.purchased_at::date                                   AS purchase_date,
    o.order_status,
    oi.price,
    oi.freight_value,
    oi.price + oi.freight_value                            AS item_total,
    o.delivered_at,
    o.estimated_delivery_at,
    (o.delivered_at::date - o.purchased_at::date)          AS delivery_days,
    (o.delivered_at::date - o.estimated_delivery_at::date) AS days_late,
    CASE
        WHEN o.delivered_at IS NULL THEN NULL
        WHEN o.delivered_at > o.estimated_delivery_at THEN 1
        ELSE 0
    END                                                    AS is_late,
    r.review_score
FROM staging.order_items oi
JOIN staging.orders o ON o.order_id = oi.order_id
LEFT JOIN staging.order_reviews r ON r.order_id = oi.order_id;
ALTER TABLE mart.fct_order_items ADD PRIMARY KEY (order_id, item_number);