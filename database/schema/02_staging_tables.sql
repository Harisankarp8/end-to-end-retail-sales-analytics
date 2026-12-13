CREATE TABLE staging.category_translations (
    product_category_name text,
    product_category_name_english text
);

CREATE TABLE staging.geolocation (
    geolocation_zip_code_prefix varchar(5),
    source_count integer,
    duplicate_count integer,
    valid_count integer,
    invalid_count integer,
    latitude numeric,
    longitude numeric,
    city_count integer,
    city_conflict boolean,
    city text,
    state_count integer,
    state_conflict boolean,
    state text
);

CREATE TABLE staging.customers (
    customer_id text,
    customer_unique_id text,
    customer_zip_code_prefix varchar(5),
    customer_city text,
    customer_state text,
    missing_geolocation boolean,
    customer_city_raw text,
    customer_state_raw text
);

CREATE TABLE staging.sellers (
    seller_id text,
    seller_zip_code_prefix varchar(5),
    seller_city text,
    seller_state text,
    missing_geolocation boolean,
    seller_city_raw text,
    seller_state_raw text
);

CREATE TABLE staging.products (
    product_id text,
    product_category_name text,
    product_name_length integer,
    product_description_length integer,
    product_photos_qty integer,
    product_weight_g integer,
    product_length_cm integer,
    product_height_cm integer,
    product_width_cm integer,
    missing_attribute boolean,
    invalid_attribute boolean,
    category text,
    translation_status text
);

CREATE TABLE staging.orders (
    order_id text,
    customer_id text,
    order_status text,
    order_purchase_timestamp timestamp without time zone,
    order_approved_at timestamp without time zone,
    order_delivered_carrier_date timestamp without time zone,
    order_delivered_customer_date timestamp without time zone,
    order_estimated_delivery_date timestamp without time zone,
    invalid_timestamp boolean,
    is_delivered boolean,
    is_cancelled boolean,
    is_completed_sales_eligible boolean,
    order_year integer,
    order_month integer,
    order_quarter integer,
    order_day_of_week text,
    order_hour integer,
    order_year_month text,
    approval_before_purchase boolean,
    carrier_before_purchase boolean,
    carrier_before_approval boolean,
    delivery_before_purchase boolean,
    delivery_before_approval boolean,
    delivery_before_carrier boolean,
    estimate_before_purchase boolean,
    invalid_sequence boolean,
    approval_duration_hours numeric,
    delivery_duration_days numeric,
    estimated_delivery_days numeric,
    delivery_delay_days integer,
    delivery_status text
);

CREATE TABLE staging.order_items (
    order_id text,
    order_item_id integer,
    product_id text,
    seller_id text,
    shipping_limit_date timestamp without time zone,
    price numeric(18,2),
    freight_value numeric(18,2),
    invalid_timestamp boolean,
    invalid_price boolean,
    zero_price boolean,
    invalid_freight_value boolean,
    zero_freight_value boolean
);

CREATE TABLE staging.payments (
    order_id text,
    payment_sequential integer,
    payment_type text,
    payment_installments integer,
    payment_value numeric(18,2),
    invalid_payment_value boolean,
    zero_payment_value boolean,
    invalid_installments boolean,
    undefined_type boolean
);

CREATE TABLE staging.reviews (
    review_id text,
    order_id text,
    review_score integer,
    review_comment_title text,
    review_comment_message text,
    review_creation_date timestamp without time zone,
    review_answer_timestamp timestamp without time zone,
    invalid_timestamp boolean,
    answer_before_creation boolean,
    repeated_review_id boolean,
    invalid_score boolean
);

CREATE TABLE staging.order_summary (
    order_id text,
    customer_id text,
    order_status text,
    order_purchase_timestamp timestamp without time zone,
    is_completed_sales_eligible boolean,
    customer_unique_id text,
    item_count integer,
    has_items boolean,
    merchandise_value numeric(18,2),
    freight_value numeric(18,2),
    payment_count integer,
    has_payment boolean,
    payment_value numeric(18,2),
    review_count integer,
    has_review boolean,
    average_review_score numeric,
    order_charge numeric(18,2),
    reconciliation_difference numeric(18,2),
    reconciliation_status text,
    freight_ratio numeric
);
