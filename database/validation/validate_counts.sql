SELECT 'category_translations' AS dataset,(SELECT count(*) FROM staging.category_translations) AS staged,(SELECT count(*) FROM core.category_translations) AS loaded
UNION ALL
SELECT 'geolocation' AS dataset,(SELECT count(*) FROM staging.geolocation) AS staged,(SELECT count(*) FROM core.geolocation) AS loaded
UNION ALL
SELECT 'customers' AS dataset,(SELECT count(*) FROM staging.customers) AS staged,(SELECT count(*) FROM core.customers) AS loaded
UNION ALL
SELECT 'sellers' AS dataset,(SELECT count(*) FROM staging.sellers) AS staged,(SELECT count(*) FROM core.sellers) AS loaded
UNION ALL
SELECT 'products' AS dataset,(SELECT count(*) FROM staging.products) AS staged,(SELECT count(*) FROM core.products) AS loaded
UNION ALL
SELECT 'orders' AS dataset,(SELECT count(*) FROM staging.orders) AS staged,(SELECT count(*) FROM core.orders) AS loaded
UNION ALL
SELECT 'order_items' AS dataset,(SELECT count(*) FROM staging.order_items) AS staged,(SELECT count(*) FROM core.order_items) AS loaded
UNION ALL
SELECT 'payments' AS dataset,(SELECT count(*) FROM staging.payments) AS staged,(SELECT count(*) FROM core.payments) AS loaded
UNION ALL
SELECT 'reviews' AS dataset,(SELECT count(*) FROM staging.reviews) AS staged,(SELECT count(*) FROM core.reviews) AS loaded
UNION ALL
SELECT 'order_summary' AS dataset,(SELECT count(*) FROM staging.order_summary) AS staged,(SELECT count(*) FROM core.order_summary) AS loaded;
