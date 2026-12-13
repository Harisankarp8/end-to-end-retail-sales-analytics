-- Q39 How are review scores distributed?
-- All recorded ratings. Missing reviews are not zero.
SELECT review_score,count(*) AS reviews,
       round(100.0*count(*)/nullif(sum(count(*)) OVER (),0),2) AS pct
FROM analytics.fact_reviews WHERE review_score IS NOT NULL GROUP BY 1 ORDER BY 1;

-- Q40 How do review scores relate to delivery timing?
-- Delivered only. Use the pre-aggregated mean per order. Unknown is separate.
SELECT delivery_status,count(*) AS delivered,count(average_review_score) AS rated_orders,
       round(avg(average_review_score),3) AS mean_score,
       round(100*avg((average_review_score<=2)::int),2) AS low_score_pct
FROM analytics.fact_orders WHERE is_completed_sales_eligible GROUP BY 1 ORDER BY 1;
