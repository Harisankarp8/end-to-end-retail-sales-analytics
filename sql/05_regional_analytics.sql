-- Q23 Which buyer states generate sales?
-- Delivered only. Region means customer state. Freight excluded.
SELECT customer_state, count(*) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_orders JOIN analytics.dim_customer USING(customer_id)
WHERE is_completed_sales_eligible
GROUP BY customer_state ORDER BY sales DESC;

-- Q24 Which cities generate the most sales?
-- Delivered only. Region means customer state. Freight excluded.
SELECT customer_state, customer_city, count(*) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_orders JOIN analytics.dim_customer USING(customer_id)
WHERE is_completed_sales_eligible
GROUP BY customer_state, customer_city ORDER BY sales DESC,1,2 LIMIT 20;

-- Q25 How does AOV vary across states?
-- Delivered only. Region means customer state. Freight excluded.
SELECT customer_state, count(*) AS orders, round(avg(merchandise_value),2) AS aov
FROM analytics.fact_orders JOIN analytics.dim_customer USING(customer_id)
WHERE is_completed_sales_eligible
GROUP BY customer_state ORDER BY aov DESC;

-- Q26 How concentrated are sales by state?
-- Delivered only. Region means customer state. Freight excluded.
SELECT customer_state, count(*) AS orders, sum(merchandise_value) AS sales,
       round(100*sum(merchandise_value)/nullif(sum(sum(merchandise_value)) OVER (),0),2) AS share_pct,
       dense_rank() OVER (ORDER BY sum(merchandise_value) DESC) AS sales_rank
FROM analytics.fact_orders JOIN analytics.dim_customer USING(customer_id)
WHERE is_completed_sales_eligible
GROUP BY customer_state ORDER BY sales_rank,customer_state;
