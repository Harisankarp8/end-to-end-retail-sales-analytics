-- Q01 How large is the observed order book?
-- All statuses for volume. Sales exclude freight and use delivered orders.
SELECT min(purchase_date) AS first_purchase, max(purchase_date) AS last_purchase,
       count(*) AS total_orders, count(*) FILTER (WHERE is_completed_sales_eligible) AS delivered,
       round(100*avg(is_completed_sales_eligible::int),2) AS delivered_pct,
       (SELECT count(*) FROM analytics.fact_sales) AS all_items,
       sum(merchandise_value) FILTER (WHERE is_completed_sales_eligible) AS sales
FROM analytics.fact_orders;

-- Q02 How are orders distributed by status?
-- All orders form the denominator.
SELECT order_status, count(*) AS orders,
       round(100.0*count(*)/nullif(sum(count(*)) OVER (),0),2) AS pct
FROM analytics.fact_orders GROUP BY 1 ORDER BY orders DESC;

-- Q03 What are completed sales and AOV?
-- Delivered merchandise only. Missing values do not enter the mean.
SELECT count(merchandise_value) AS priced_orders, sum(merchandise_value) AS sales,
       round(avg(merchandise_value),2) AS aov
FROM analytics.fact_orders
WHERE is_completed_sales_eligible;

-- Q04 How many buyers and sellers were active?
-- Distinct identities in delivered activity. Count each fact separately.
SELECT (SELECT count(DISTINCT customer_unique_id) FROM analytics.fact_orders
WHERE is_completed_sales_eligible) AS buyers,
       (SELECT count(DISTINCT seller_id) FROM analytics.fact_sales
WHERE is_completed_sales_eligible) AS sellers;

-- Q05 How heavy is freight and how well do payments reconcile?
-- All statuses. Freight is a ratio of totals. Missing components stay separate.
SELECT coalesce(reconciliation_status,'ALL') AS outcome, count(*) AS orders,
       sum(merchandise_value) AS merchandise, sum(freight_value) AS freight,
       round(100*sum(freight_value)/nullif(sum(merchandise_value),0),2) AS freight_pct
FROM analytics.fact_orders GROUP BY GROUPING SETS ((reconciliation_status),()) ORDER BY 1;
