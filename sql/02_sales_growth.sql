-- Q06 How much was sold each month?
-- Observed delivered purchase months only. Absent months are not imputed.
SELECT date_trunc('month',purchase_date)::date AS month_start,
       count(*) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1 ORDER BY 1;

-- Q07 How did sales vary by quarter?
-- Delivered purchase dates. Flag partial or sparse periods outside Jan 2017?Jul 2018.
SELECT date_trunc('quarter',purchase_date)::date AS period_start,
       count(*) AS orders, sum(merchandise_value) AS sales,
       round(avg(merchandise_value),2) AS aov,
       CASE WHEN min(purchase_date) < DATE '2017-01-01'
              OR date_trunc('quarter',max(purchase_date)) + interval '3 months' > DATE '2018-08-01'
            THEN 'partial or sparse' ELSE 'full window' END AS coverage
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1 ORDER BY 1;

-- Q08 How did sales vary by year?
-- Delivered purchase dates. Flag partial or sparse periods outside Jan 2017?Jul 2018.
SELECT date_trunc('year',purchase_date)::date AS period_start,
       count(*) AS orders, sum(merchandise_value) AS sales,
       round(avg(merchandise_value),2) AS aov,
       CASE WHEN min(purchase_date) < DATE '2017-01-01'
              OR date_trunc('year',max(purchase_date)) + interval '1 year' > DATE '2018-08-01'
            THEN 'partial or sparse' ELSE 'full window' END AS coverage
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1 ORDER BY 1;

-- Q09 How did monthly sales grow month over month?
-- Delivered, comparable complete months only. Exclude sparse 2016 and partial August 2018.
WITH monthly AS (
SELECT date_trunc('month',purchase_date)::date AS month_start,
       count(*) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
  AND purchase_date >= DATE '2017-01-01' AND purchase_date < DATE '2018-08-01'
GROUP BY 1
)
SELECT a.month_start, b.month_start AS baseline, a.sales, b.sales AS prior_sales,
       round(100*(a.sales-b.sales)/nullif(b.sales,0),2) AS growth_pct
FROM monthly a JOIN monthly b ON b.month_start=a.month_start-interval '1 month'
ORDER BY 1;

-- Q10 How did monthly sales grow year over year?
-- Delivered, comparable complete months only. Exclude sparse 2016 and partial August 2018.
WITH monthly AS (
SELECT date_trunc('month',purchase_date)::date AS month_start,
       count(*) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
  AND purchase_date >= DATE '2017-01-01' AND purchase_date < DATE '2018-08-01'
GROUP BY 1
)
SELECT a.month_start, b.month_start AS baseline, a.sales, b.sales AS prior_sales,
       round(100*(a.sales-b.sales)/nullif(b.sales,0),2) AS growth_pct
FROM monthly a JOIN monthly b ON b.month_start=a.month_start-interval '1 year'
ORDER BY 1;

-- Q11 How did completed sales accumulate?
-- Observed delivered purchase months including partial months.
WITH monthly AS (
SELECT date_trunc('month',purchase_date)::date AS month_start,
       count(*) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1
)
SELECT month_start, sales,
       sum(sales) OVER (ORDER BY month_start ROWS UNBOUNDED PRECEDING) AS cumulative_sales
FROM monthly ORDER BY 1;
