-- Q27 Which sellers lead merchandise sales?
-- Top 20 delivered-line sellers, ID breaks ties.
SELECT seller_id, count(*) AS items, count(DISTINCT order_id) AS orders, sum(merchandise_value) AS sales
FROM analytics.fact_sales WHERE is_completed_sales_eligible
GROUP BY 1 ORDER BY sales DESC,seller_id LIMIT 20;

-- Q28 How much does each seller contribute?
-- Delivered line merchandise only.
SELECT seller_id, sum(merchandise_value) AS sales,
       round(100*sum(merchandise_value)/nullif(sum(sum(merchandise_value)) OVER (),0),2) AS share_pct
FROM analytics.fact_sales WHERE is_completed_sales_eligible
GROUP BY 1 ORDER BY sales DESC,seller_id;

-- Q29 How many sellers account for 80% of sales?
-- Delivered only. Include crossing seller. Break ties by seller ID.
WITH totals AS (
SELECT 'seller' AS level, seller_id AS entity, sum(merchandise_value) AS sales
FROM analytics.fact_sales WHERE is_completed_sales_eligible GROUP BY seller_id
), ranked AS (
    SELECT *, sum(sales) OVER (PARTITION BY level) AS total,
           row_number() OVER w AS position, sum(sales) OVER w AS running
    FROM totals
    WINDOW w AS (PARTITION BY level ORDER BY sales DESC,entity ROWS UNBOUNDED PRECEDING)
)
SELECT level,entity,position,sales,round(100*running/nullif(total,0),3) AS cumulative_pct,
       running-sales < total*0.8 AS in_first_80_pct
FROM ranked ORDER BY level,position;

-- Q30 How satisfied are customers on single-seller orders?
-- Delivered only. Exclude shared orders. Average reviews per order first. Require 30 rated orders.
WITH single_seller AS (
    SELECT order_id,min(seller_id) AS seller_id
    FROM analytics.fact_sales WHERE is_completed_sales_eligible
    GROUP BY order_id HAVING count(DISTINCT seller_id)=1
), ratings AS (
    SELECT order_id,avg(review_score) AS rating,count(review_score) AS reviews
    FROM analytics.fact_reviews WHERE is_completed_sales_eligible GROUP BY 1
)
SELECT seller_id,count(rating) AS rated_orders,sum(reviews) AS reviews,round(avg(rating),3) AS mean_score
FROM single_seller JOIN ratings USING(order_id)
GROUP BY 1 HAVING count(rating)>=30 ORDER BY mean_score DESC,seller_id;
