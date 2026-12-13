WITH items AS (
  SELECT order_id,count(*) n,sum(price) m,sum(freight_value) f FROM core.order_items GROUP BY order_id
), paid AS (
  SELECT order_id,count(*) n,sum(payment_value) p FROM core.payments GROUP BY order_id
), reviews AS (
  SELECT order_id,count(*) n,avg(review_score) rating FROM core.reviews GROUP BY order_id
), mismatches AS (
  SELECT o.order_id FROM core.orders o
  JOIN core.customers c USING(customer_id)
  LEFT JOIN items i USING(order_id)
  LEFT JOIN paid p USING(order_id)
  LEFT JOIN reviews r USING(order_id)
  LEFT JOIN core.order_summary s USING(order_id)
  WHERE (s.customer_id,s.customer_unique_id,s.order_status,s.order_purchase_timestamp,s.is_completed_sales_eligible,
         s.item_count,s.payment_count,s.review_count,s.has_items,s.has_payment,s.has_review,
         s.merchandise_value,s.freight_value,s.order_charge,s.payment_value,s.reconciliation_difference,s.reconciliation_status)
  IS DISTINCT FROM
        (o.customer_id,c.customer_unique_id,o.order_status,o.order_purchase_timestamp,o.order_status='delivered',
         coalesce(i.n,0),coalesce(p.n,0),coalesce(r.n,0),i.n IS NOT NULL,p.n IS NOT NULL,r.n IS NOT NULL,
         i.m,i.f,i.m+i.f,p.p,p.p-i.m-i.f,
         CASE WHEN i.n IS NULL THEN 'missing_items' WHEN p.n IS NULL THEN 'missing_payment'
         WHEN abs(p.p-i.m-i.f)<=0.01 THEN 'matched' ELSE 'mismatched' END)
  OR (r.rating IS NULL)<>(s.average_review_score IS NULL)
  OR abs(r.rating-s.average_review_score)>0.000000001
)
SELECT (SELECT count(*) FROM mismatches) AS inconsistent_orders,
 (SELECT count(*) FROM core.products x LEFT JOIN core.category_translations t USING(product_category_name)
  WHERE x.category IS DISTINCT FROM coalesce(t.product_category_name_english,x.product_category_name,'Unknown Category')
     OR x.translation_status <> CASE WHEN x.product_category_name IS NULL THEN 'missing'
        WHEN t.product_category_name_english IS NULL THEN 'untranslated' ELSE 'translated' END) AS bad_categories,
 (SELECT count(*) FROM core.customers c LEFT JOIN core.geolocation g ON c.customer_zip_code_prefix=g.geolocation_zip_code_prefix
   WHERE c.missing_geolocation<>(g.geolocation_zip_code_prefix IS NULL)) AS bad_customer_flags,
 (SELECT count(*) FROM core.sellers s LEFT JOIN core.geolocation g ON s.seller_zip_code_prefix=g.geolocation_zip_code_prefix
   WHERE s.missing_geolocation<>(g.geolocation_zip_code_prefix IS NULL)) AS bad_seller_flags;
