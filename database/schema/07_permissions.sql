-- Fixed object list. ETL cannot issue DDL, DELETE, TRUNCATE or arbitrary MAINTAIN.
CREATE PROCEDURE staging.finish_load()
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog AS $$
BEGIN
  WITH events AS (
    SELECT unnest(ARRAY[order_purchase_timestamp,order_approved_at,order_delivered_carrier_date,
       order_delivered_customer_date,order_estimated_delivery_date])::date AS d FROM core.orders
    UNION ALL SELECT shipping_limit_date::date FROM core.order_items
    UNION ALL SELECT review_creation_date::date FROM core.reviews
    UNION ALL SELECT review_answer_timestamp::date FROM core.reviews
  ), bounds AS (SELECT min(d) AS lo,max(d) AS hi FROM events),
  days AS (SELECT lo+n AS d FROM bounds CROSS JOIN LATERAL generate_series(0,hi-lo) n)
  INSERT INTO analytics.dim_date
  SELECT d,extract(year FROM d),extract(quarter FROM d),extract(month FROM d),
       to_char(d,'FMMonth'),to_char(d,'YYYY-MM'),extract(day FROM d),
       extract(isodow FROM d),extract(isodow FROM d)>=6 FROM days
  ON CONFLICT (full_date) DO NOTHING;
  ANALYZE staging.category_translations;
  ANALYZE staging.geolocation;
  ANALYZE staging.customers;
  ANALYZE staging.sellers;
  ANALYZE staging.products;
  ANALYZE staging.orders;
  ANALYZE staging.order_items;
  ANALYZE staging.payments;
  ANALYZE staging.reviews;
  ANALYZE staging.order_summary;
  ANALYZE core.category_translations;
  ANALYZE core.geolocation;
  ANALYZE core.customers;
  ANALYZE core.sellers;
  ANALYZE core.products;
  ANALYZE core.orders;
  ANALYZE core.order_items;
  ANALYZE core.payments;
  ANALYZE core.reviews;
  ANALYZE core.order_summary;
  ANALYZE analytics.dim_date;
END $$;
REVOKE ALL ON PROCEDURE staging.finish_load() FROM PUBLIC;
GRANT CONNECT ON DATABASE retail_analytics TO retail_etl, retail_reader;
GRANT USAGE ON SCHEMA staging, core TO retail_etl;
GRANT SELECT, INSERT ON ALL TABLES IN SCHEMA staging, core TO retail_etl;
GRANT EXECUTE ON PROCEDURE staging.finish_load() TO retail_etl;
GRANT USAGE ON SCHEMA analytics TO retail_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA analytics TO retail_reader;
