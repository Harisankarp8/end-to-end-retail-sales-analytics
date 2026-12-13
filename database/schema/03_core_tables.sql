CREATE TABLE core.category_translations (
    product_category_name text NOT NULL,
    product_category_name_english text NOT NULL,
    PRIMARY KEY (product_category_name)
);

CREATE TABLE core.geolocation (
    geolocation_zip_code_prefix varchar(5) NOT NULL,
    source_count integer NOT NULL,
    duplicate_count integer NOT NULL,
    valid_count integer NOT NULL,
    invalid_count integer NOT NULL,
    latitude numeric NOT NULL,
    longitude numeric NOT NULL,
    city_count integer NOT NULL,
    city_conflict boolean NOT NULL,
    city text,
    state_count integer NOT NULL,
    state_conflict boolean NOT NULL,
    state text,
    PRIMARY KEY (geolocation_zip_code_prefix)
);

CREATE TABLE core.customers (
    customer_id text NOT NULL,
    customer_unique_id text NOT NULL,
    customer_zip_code_prefix varchar(5) NOT NULL,
    customer_city text NOT NULL,
    customer_state text NOT NULL,
    missing_geolocation boolean NOT NULL,
    customer_city_raw text NOT NULL,
    customer_state_raw text NOT NULL,
    PRIMARY KEY (customer_id)
);

CREATE TABLE core.sellers (
    seller_id text NOT NULL,
    seller_zip_code_prefix varchar(5) NOT NULL,
    seller_city text NOT NULL,
    seller_state text NOT NULL,
    missing_geolocation boolean NOT NULL,
    seller_city_raw text NOT NULL,
    seller_state_raw text NOT NULL,
    PRIMARY KEY (seller_id)
);

CREATE TABLE core.products (
    product_id text NOT NULL,
    product_category_name text,
    product_name_length integer,
    product_description_length integer,
    product_photos_qty integer,
    product_weight_g integer,
    product_length_cm integer,
    product_height_cm integer,
    product_width_cm integer,
    missing_attribute boolean NOT NULL,
    invalid_attribute boolean NOT NULL,
    category text NOT NULL,
    translation_status text NOT NULL,
    PRIMARY KEY (product_id)
);

CREATE TABLE core.orders (
    order_id text NOT NULL,
    customer_id text NOT NULL,
    order_status text NOT NULL,
    order_purchase_timestamp timestamp without time zone NOT NULL,
    order_approved_at timestamp without time zone,
    order_delivered_carrier_date timestamp without time zone,
    order_delivered_customer_date timestamp without time zone,
    order_estimated_delivery_date timestamp without time zone NOT NULL,
    invalid_timestamp boolean NOT NULL,
    is_delivered boolean NOT NULL,
    is_cancelled boolean NOT NULL,
    is_completed_sales_eligible boolean NOT NULL,
    order_year integer NOT NULL,
    order_month integer NOT NULL,
    order_quarter integer NOT NULL,
    order_day_of_week text NOT NULL,
    order_hour integer NOT NULL,
    order_year_month text NOT NULL,
    approval_before_purchase boolean NOT NULL,
    carrier_before_purchase boolean NOT NULL,
    carrier_before_approval boolean NOT NULL,
    delivery_before_purchase boolean NOT NULL,
    delivery_before_approval boolean NOT NULL,
    delivery_before_carrier boolean NOT NULL,
    estimate_before_purchase boolean NOT NULL,
    invalid_sequence boolean NOT NULL,
    approval_duration_hours numeric,
    delivery_duration_days numeric,
    estimated_delivery_days numeric,
    delivery_delay_days integer,
    delivery_status text NOT NULL,
    PRIMARY KEY (order_id)
);

CREATE TABLE core.order_items (
    order_id text NOT NULL,
    order_item_id integer NOT NULL,
    product_id text NOT NULL,
    seller_id text NOT NULL,
    shipping_limit_date timestamp without time zone NOT NULL,
    price numeric(18,2) NOT NULL,
    freight_value numeric(18,2) NOT NULL,
    invalid_timestamp boolean NOT NULL,
    invalid_price boolean NOT NULL,
    zero_price boolean NOT NULL,
    invalid_freight_value boolean NOT NULL,
    zero_freight_value boolean NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE core.payments (
    order_id text NOT NULL,
    payment_sequential integer NOT NULL,
    payment_type text NOT NULL,
    payment_installments integer NOT NULL,
    payment_value numeric(18,2) NOT NULL,
    invalid_payment_value boolean NOT NULL,
    zero_payment_value boolean NOT NULL,
    invalid_installments boolean NOT NULL,
    undefined_type boolean NOT NULL,
    PRIMARY KEY (order_id, payment_sequential)
);

CREATE TABLE core.reviews (
    review_id text NOT NULL,
    order_id text NOT NULL,
    review_score integer NOT NULL,
    review_comment_title text,
    review_comment_message text,
    review_creation_date timestamp without time zone NOT NULL,
    review_answer_timestamp timestamp without time zone NOT NULL,
    invalid_timestamp boolean NOT NULL,
    answer_before_creation boolean NOT NULL,
    repeated_review_id boolean NOT NULL,
    invalid_score boolean NOT NULL,
    PRIMARY KEY (review_id, order_id)
);

CREATE TABLE core.order_summary (
    order_id text NOT NULL,
    customer_id text NOT NULL,
    order_status text NOT NULL,
    order_purchase_timestamp timestamp without time zone NOT NULL,
    is_completed_sales_eligible boolean NOT NULL,
    customer_unique_id text NOT NULL,
    item_count integer NOT NULL,
    has_items boolean NOT NULL,
    merchandise_value numeric(18,2),
    freight_value numeric(18,2),
    payment_count integer NOT NULL,
    has_payment boolean NOT NULL,
    payment_value numeric(18,2),
    review_count integer NOT NULL,
    has_review boolean NOT NULL,
    average_review_score numeric,
    order_charge numeric(18,2),
    reconciliation_difference numeric(18,2),
    reconciliation_status text NOT NULL,
    freight_ratio numeric,
    PRIMARY KEY (order_id)
);
