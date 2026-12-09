CREATE SCHEMA IF NOT EXISTS staging;

DROP TABLE IF EXISTS staging.orders CASCADE;
CREATE TABLE staging.orders AS
SELECT
    order_id,
    customer_id,
    order_status,
    NULLIF(order_purchase_timestamp, '')::timestamp          AS purchased_at,
    NULLIF(order_approved_at, '')::timestamp                 AS approved_at,
    NULLIF(order_delivered_carrier_date, '')::timestamp      AS shipped_at,
    NULLIF(order_delivered_customer_date, '')::timestamp     AS delivered_at,
    NULLIF(order_estimated_delivery_date, '')::timestamp     AS estimated_delivery_at
FROM raw.orders;

DROP TABLE IF EXISTS staging.customers CASCADE;
CREATE TABLE staging.customers AS
SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix AS zip_prefix,
    INITCAP(customer_city)   AS city,
    UPPER(customer_state)    AS state
FROM raw.customers;

DROP TABLE IF EXISTS staging.order_items CASCADE;
CREATE TABLE staging.order_items AS
SELECT
    order_id,
    order_item_id::int                         AS item_number,
    product_id,
    seller_id,
    NULLIF(shipping_limit_date, '')::timestamp AS shipping_limit_at,
    price::numeric(10,2)                       AS price,
    freight_value::numeric(10,2)               AS freight_value
FROM raw.order_items;

DROP TABLE IF EXISTS staging.order_payments CASCADE;
CREATE TABLE staging.order_payments AS
SELECT
    order_id,
    payment_sequential::int       AS payment_sequence,
    payment_type,
    payment_installments::int     AS installments,
    payment_value::numeric(10,2)  AS payment_value
FROM raw.order_payments;

-- Keep ONE review per order (the latest)
DROP TABLE IF EXISTS staging.order_reviews CASCADE;
CREATE TABLE staging.order_reviews AS
SELECT
    review_id,
    order_id,
    review_score::int                              AS review_score,
    NULLIF(review_creation_date, '')::timestamp    AS review_created_at,
    NULLIF(review_answer_timestamp, '')::timestamp AS review_answered_at
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY order_id
               ORDER BY review_answer_timestamp DESC, review_id
           ) AS rn
    FROM raw.order_reviews
) r
WHERE rn = 1;

DROP TABLE IF EXISTS staging.products CASCADE;
CREATE TABLE staging.products AS
SELECT
    p.product_id,
    COALESCE(t.product_category_name_english,
             p.product_category_name, 'unknown')  AS category,
    NULLIF(p.product_weight_g, '')::numeric       AS weight_g
FROM raw.products p
LEFT JOIN raw.category_translation t
       ON p.product_category_name = t.product_category_name;