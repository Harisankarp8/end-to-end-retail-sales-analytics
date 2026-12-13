ALTER TABLE core.orders
  ADD FOREIGN KEY (customer_id) REFERENCES core.customers,
  ADD CHECK (is_delivered = (order_status='delivered') AND is_completed_sales_eligible=is_delivered);
ALTER TABLE core.order_items
  ADD FOREIGN KEY (order_id) REFERENCES core.orders,
  ADD FOREIGN KEY (product_id) REFERENCES core.products,
  ADD FOREIGN KEY (seller_id) REFERENCES core.sellers;
ALTER TABLE core.payments ADD FOREIGN KEY (order_id) REFERENCES core.orders;
ALTER TABLE core.reviews ADD FOREIGN KEY (order_id) REFERENCES core.orders,
  ADD CHECK (review_score BETWEEN 1 AND 5);
ALTER TABLE core.order_summary
  ADD FOREIGN KEY (order_id) REFERENCES core.orders,
  ADD FOREIGN KEY (customer_id) REFERENCES core.customers;
ALTER TABLE core.customers ADD CHECK (customer_zip_code_prefix ~ '^[0-9]{5}$');
ALTER TABLE core.sellers ADD CHECK (seller_zip_code_prefix ~ '^[0-9]{5}$');
ALTER TABLE core.geolocation ADD CHECK (geolocation_zip_code_prefix ~ '^[0-9]{5}$'),
  ADD CHECK (latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180);
