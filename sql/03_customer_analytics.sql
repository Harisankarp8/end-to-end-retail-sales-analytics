-- Q12 How many customers purchased again?
-- Repeat means two or more delivered orders per persistent identity.
WITH buyers AS (
SELECT customer_unique_id, count(*) AS frequency, sum(merchandise_value) AS monetary,
       max(purchase_date) AS last_purchase
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1
)
SELECT count(*) AS buyers, count(*) FILTER (WHERE frequency>=2) AS repeat_buyers,
       round(100*avg((frequency>=2)::int),2) AS repeat_pct FROM buyers;

-- Q13 How frequently did customers buy?
-- Delivered orders per persistent buyer.
WITH buyers AS (
SELECT customer_unique_id, count(*) AS frequency, sum(merchandise_value) AS monetary,
       max(purchase_date) AS last_purchase
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1
)
SELECT frequency, count(*) AS buyers, sum(monetary) AS sales
FROM buyers GROUP BY 1 ORDER BY 1;

-- Q14 Which buyers generated the most merchandise sales?
-- Delivered only. Top 20 with ID tie-break. Keep IDs private.
WITH buyers AS (
SELECT customer_unique_id, count(*) AS frequency, sum(merchandise_value) AS monetary,
       max(purchase_date) AS last_purchase
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1
)
SELECT * FROM buyers ORDER BY monetary DESC, customer_unique_id LIMIT 20;

-- Q15 What are each buyer’s RFM metrics?
-- Delivered orders only. Reference is the latest eligible purchase plus one day.
WITH buyers AS (
SELECT customer_unique_id, count(*) AS frequency, sum(merchandise_value) AS monetary,
       max(purchase_date) AS last_purchase
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1
), metrics AS (
    SELECT *, max(last_purchase) OVER () + 1 AS reference_date FROM buyers
), rfm AS (
    SELECT *, reference_date-last_purchase AS recency_days FROM metrics
)
SELECT * FROM rfm ORDER BY customer_unique_id;

-- Q16 Which RFM segments merit attention?
-- Delivered. Inclusive boundaries keep ties together. Apply rules in order.
WITH buyers AS (
SELECT customer_unique_id, count(*) AS frequency, sum(merchandise_value) AS monetary,
       max(purchase_date) AS last_purchase
FROM analytics.fact_orders
WHERE is_completed_sales_eligible
GROUP BY 1
), metrics AS (
    SELECT *, max(last_purchase) OVER () + 1 AS reference_date FROM buyers
), rfm AS (
    SELECT *, reference_date-last_purchase AS recency_days FROM metrics
), segmented AS (
    SELECT *, CASE
        WHEN frequency>=2 AND recency_days<=90 AND monetary>=300 THEN 'Recent high-value repeat'
        WHEN frequency>=2 AND recency_days<=90 THEN 'Recent repeat'
        WHEN frequency>=2 THEN 'Dormant repeat'
        WHEN recency_days<=90 THEN 'Recent single'
        ELSE 'Older single' END AS segment
    FROM rfm
)
SELECT segment, count(*) AS buyers, sum(monetary) AS sales,
       round(avg(recency_days),1) AS mean_recency_days
FROM segmented GROUP BY 1 ORDER BY buyers DESC;

-- Q17 How many acquired buyers return in subsequent months?
-- First observed delivered order defines cohort. Jan 2017–Jul 2018 only for reporting. Month zero is acquisition.
WITH activity AS (
    SELECT DISTINCT customer_unique_id, date_trunc('month',purchase_date)::date AS active_month
    FROM analytics.fact_orders
WHERE is_completed_sales_eligible
), tagged AS (
    SELECT *, min(active_month) OVER (PARTITION BY customer_unique_id) AS cohort FROM activity
), counts AS (
    SELECT cohort, active_month, count(*) AS buyers FROM tagged
    WHERE cohort >= DATE '2017-01-01' GROUP BY 1,2
)
SELECT c.cohort, m.dt::date AS active_month,
       (extract(year FROM m.dt)-extract(year FROM c.cohort))*12
          + extract(month FROM m.dt)-extract(month FROM c.cohort) AS month_number,
       c.buyers AS acquired, coalesce(a.buyers,0) AS active,
       round(100.0*coalesce(a.buyers,0)/nullif(c.buyers,0),2) AS retention_pct
FROM counts c
CROSS JOIN LATERAL generate_series(c.cohort::timestamp,timestamp '2018-07-01',interval '1 month') m(dt)
LEFT JOIN counts a ON a.cohort=c.cohort AND a.active_month=m.dt
WHERE c.cohort=c.active_month ORDER BY 1,2;
