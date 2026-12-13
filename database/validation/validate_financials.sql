-- Independent order-level totals. Never sum item rows alongside raw payment rows.
SELECT coalesce(order_status,'all') AS scope, count(*) AS orders,
       sum(merchandise_value), sum(freight_value), sum(order_charge), sum(payment_value),
       count(*) FILTER (WHERE reconciliation_status='matched'),
       count(*) FILTER (WHERE reconciliation_status='mismatched'),
       count(*) FILTER (WHERE NOT has_items), count(*) FILTER (WHERE NOT has_payment)
FROM core.order_summary
GROUP BY GROUPING SETS ((),(order_status))
HAVING grouping(order_status)=1 OR order_status='delivered'
ORDER BY 1;
