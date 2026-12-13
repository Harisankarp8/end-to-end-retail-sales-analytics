-- Q18 Which categories drive sales?
-- Delivered lines. Distinct order counts overlap across categories.
SELECT category, count(*) AS items, count(DISTINCT order_id) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_sales JOIN analytics.dim_product USING(product_id)
WHERE is_completed_sales_eligible
GROUP BY 1 ORDER BY sales DESC;

-- Q19 Which products lead by sales?
-- Delivered lines. Break top-20 ties by product ID.
SELECT product_id, category, count(*) AS items, count(DISTINCT order_id) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_sales JOIN analytics.dim_product USING(product_id)
WHERE is_completed_sales_eligible
GROUP BY 1,2 ORDER BY sales DESC,product_id LIMIT 20;

-- Q20 What is each category’s sales share?
-- All delivered merchandise including unknown categories.
SELECT category, sum(merchandise_value) AS sales,
       round(100*sum(merchandise_value)/nullif(sum(sum(merchandise_value)) OVER (),0),2) AS share_pct
FROM analytics.fact_sales JOIN analytics.dim_product USING(product_id)
WHERE is_completed_sales_eligible
GROUP BY 1 ORDER BY sales DESC;

-- Q21 How concentrated are product and category sales?
-- Delivered only. Include the entity crossing 80%. Identifier breaks ties.
WITH totals AS (
SELECT CASE WHEN grouping(product_id)=1 THEN 'category' ELSE 'product' END AS level,
       coalesce(product_id,category) AS entity, sum(merchandise_value) AS sales
FROM analytics.fact_sales JOIN analytics.dim_product USING(product_id)
WHERE is_completed_sales_eligible
GROUP BY GROUPING SETS ((category),(product_id))
), ranked AS (
    SELECT *, sum(sales) OVER (PARTITION BY level) AS total,
           row_number() OVER w AS position, sum(sales) OVER w AS running
    FROM totals
    WINDOW w AS (PARTITION BY level ORDER BY sales DESC,entity ROWS UNBOUNDED PRECEDING)
)
SELECT level,entity,position,sales,round(100*running/nullif(total,0),3) AS cumulative_pct,
       running-sales < total*0.8 AS in_first_80_pct
FROM ranked ORDER BY level,position;

-- Q22 Which established categories have the lowest merchandise per order?
-- Delivered. Require 100 distinct orders and exclude unknown category. Bottom ten.
SELECT category, count(*) AS items, count(DISTINCT order_id) AS orders, sum(merchandise_value) AS sales,
       round(sum(merchandise_value)/nullif(count(DISTINCT order_id),0),2) AS category_value_per_order
FROM analytics.fact_sales JOIN analytics.dim_product USING(product_id)
WHERE is_completed_sales_eligible AND translation_status<>'missing'
GROUP BY 1 HAVING count(DISTINCT order_id)>=100
ORDER BY category_value_per_order,category LIMIT 10;
