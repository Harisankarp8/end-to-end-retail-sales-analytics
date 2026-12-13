-- Q31 How long does delivery take?
-- Delivered only. Exclude null durations from mean.
SELECT count(*) AS delivered, count(delivery_duration_days) AS timed,
       count(*)-count(delivery_duration_days) AS missing_duration,
       round(avg(delivery_duration_days),2) AS mean_days
FROM analytics.fact_orders WHERE is_completed_sales_eligible;

-- Q32 How often are deliveries early, on time, late or unknown?
-- Delivered only. Unknown has no known-rate percentage.
SELECT delivery_status,count(*) AS orders,
       round(100.0*count(*)/nullif(sum(count(*)) OVER (),0),2) AS all_pct,
       CASE WHEN delivery_status IN ('Early','On Time','Late') THEN
         round(100.0*count(*)/nullif(sum(count(*)) FILTER (WHERE delivery_status IN ('Early','On Time','Late')) OVER (),0),2)
       END AS known_pct
FROM analytics.fact_orders WHERE is_completed_sales_eligible GROUP BY 1 ORDER BY 1;

-- Q33 Where is late delivery most frequent?
-- Delivered only. Late share uses known outcomes.
SELECT customer_state,count(*) AS delivered,
       count(*) FILTER (WHERE delivery_status IN ('Early','On Time','Late')) AS known,
       count(*) FILTER (WHERE delivery_status='Unknown') AS unknown,
       count(*) FILTER (WHERE delivery_status='Late') AS late,
       round(100.0*count(*) FILTER (WHERE delivery_status='Late')/
             nullif(count(*) FILTER (WHERE delivery_status IN ('Early','On Time','Late')),0),2) AS late_pct
FROM analytics.fact_orders JOIN analytics.dim_customer USING(customer_id)
WHERE is_completed_sales_eligible
GROUP BY 1 ORDER BY late_pct DESC NULLS LAST,1;

-- Q34 Which categories have the highest freight burden?
-- Delivered lines. At least 100 distinct orders. Top ten by ratio of totals.
SELECT category, count(*) AS items, count(DISTINCT order_id) AS orders,sum(merchandise_value) AS sales,sum(freight_value) AS freight,
       round(100*sum(freight_value)/nullif(sum(merchandise_value),0),2) AS freight_pct
FROM analytics.fact_sales JOIN analytics.dim_product USING(product_id)
WHERE is_completed_sales_eligible
GROUP BY 1 HAVING count(DISTINCT order_id)>=100
ORDER BY freight_pct DESC NULLS LAST,1 LIMIT 10;

-- Q35 How often are orders canceled or unavailable by state?
-- All statuses. Use all orders in each customer state.
SELECT customer_state,count(*) AS orders,
       count(*) FILTER (WHERE order_status='canceled') AS canceled,
       count(*) FILTER (WHERE order_status='unavailable') AS unavailable,
       round(100*avg((order_status='canceled')::int),2) AS canceled_pct,
       round(100*avg((order_status='unavailable')::int),2) AS unavailable_pct
FROM analytics.fact_orders JOIN analytics.dim_customer USING(customer_id)
GROUP BY 1 ORDER BY orders DESC;
