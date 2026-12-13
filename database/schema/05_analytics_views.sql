CREATE TABLE analytics.dim_date (
  full_date date PRIMARY KEY, year integer NOT NULL, quarter integer NOT NULL,
  month_number integer NOT NULL, month_name text NOT NULL, year_month text NOT NULL,
  day_of_month integer NOT NULL, day_of_week integer NOT NULL, is_weekend boolean NOT NULL
);

-- Reporting dimensions keep the order-specific address, even for returning buyers.
CREATE VIEW analytics.dim_customer AS
SELECT c.customer_id, c.customer_unique_id, c.customer_city, c.customer_state,
       g.geolocation_zip_code_prefix AS geography_key, c.missing_geolocation
FROM core.customers c LEFT JOIN core.geolocation g
ON g.geolocation_zip_code_prefix=c.customer_zip_code_prefix;
CREATE VIEW analytics.dim_seller AS
SELECT s.seller_id,s.seller_city,s.seller_state,g.geolocation_zip_code_prefix AS geography_key,
       s.missing_geolocation
FROM core.sellers s LEFT JOIN core.geolocation g
ON g.geolocation_zip_code_prefix=s.seller_zip_code_prefix;
CREATE VIEW analytics.dim_product AS
SELECT product_id, category, product_category_name, translation_status, product_weight_g,
       product_length_cm, product_width_cm, product_height_cm FROM core.products;
CREATE VIEW analytics.dim_geography AS
SELECT geolocation_zip_code_prefix AS geography_key, city, state, latitude, longitude,
       city_conflict, state_conflict FROM core.geolocation;
CREATE VIEW analytics.dim_order_status AS
SELECT DISTINCT order_status, order_status='delivered' AS is_completed_sales_eligible FROM core.orders;

CREATE VIEW analytics.fact_orders AS
SELECT s.*, o.order_purchase_timestamp::date AS purchase_date,
       o.order_approved_at, o.order_delivered_carrier_date, o.order_delivered_customer_date,
       o.order_estimated_delivery_date, o.approval_duration_hours, o.delivery_duration_days,
       o.estimated_delivery_days, o.delivery_delay_days, o.delivery_status, o.invalid_sequence
FROM core.order_summary s JOIN core.orders o USING(order_id);
CREATE VIEW analytics.fact_sales AS
SELECT i.order_id,i.order_item_id,i.product_id,i.seller_id,o.customer_id,o.order_status,
       o.order_purchase_timestamp::date AS purchase_date,o.is_completed_sales_eligible,
       i.price AS merchandise_value,i.freight_value,i.shipping_limit_date
FROM core.order_items i JOIN core.orders o USING(order_id);
CREATE VIEW analytics.fact_payments AS
SELECT p.order_id,p.payment_sequential,o.customer_id,o.order_status,
       o.order_purchase_timestamp::date AS purchase_date,o.is_completed_sales_eligible,
       p.payment_type,p.payment_installments,p.payment_value
FROM core.payments p JOIN core.orders o USING(order_id);
CREATE VIEW analytics.fact_reviews AS
SELECT r.review_id,r.order_id,o.customer_id,o.order_status,
       o.order_purchase_timestamp::date AS purchase_date,o.is_completed_sales_eligible,
       r.review_score,r.review_creation_date,r.review_answer_timestamp
FROM core.reviews r JOIN core.orders o USING(order_id);
