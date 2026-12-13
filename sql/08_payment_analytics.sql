-- Q36 Which payment methods dominate records and value?
-- All recorded payments regardless of order status.
SELECT payment_type,count(*) AS records,sum(payment_value) AS paid,
       round(100.0*count(*)/nullif(sum(count(*)) OVER (),0),2) AS record_pct,
       round(100*sum(payment_value)/nullif(sum(sum(payment_value)) OVER (),0),2) AS value_pct
FROM analytics.fact_payments GROUP BY 1 ORDER BY paid DESC;

-- Q37 Which installment counts are used?
-- All payment records. Retain zero installments as flagged source anomalies.
SELECT payment_type,payment_installments,count(*) AS records,
       sum(payment_value) AS paid,round(avg(payment_value),2) AS mean_payment
FROM analytics.fact_payments GROUP BY 1,2 ORDER BY 1,2;

-- Q38 How many paid orders include vouchers?
-- All statuses with payment records. A voucher is not evidence of a discount.
SELECT count(DISTINCT order_id) AS orders_with_records,
       count(DISTINCT order_id) FILTER (WHERE payment_type='voucher') AS voucher_orders,
       count(*) FILTER (WHERE payment_type='voucher') AS voucher_records,
       sum(payment_value) FILTER (WHERE payment_type='voucher') AS voucher_value
FROM analytics.fact_payments;
