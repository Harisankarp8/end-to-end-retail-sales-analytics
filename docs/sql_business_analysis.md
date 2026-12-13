# Stage 5 | SQL business analysis

Run from the repository root using the existing private reader configuration.

```powershell
& 'D:\RetailAnalyticsDev\venvs\retail-analytics\Scripts\python.exe' -B scripts/run_business_analysis.py
```

The runner checks four controls, uses a repeatable-read, read-only transaction and exports UTF-8 CSVs to ignored outputs/sql/. Empty fields represent null. Use --check-only for controls or --retry-failed to reuse prior successful files for the same snapshot. A full run refreshes every result. Check execution.csv before using exports.

| ID | Business question | Technique | Grain | Rows | Interpretation |
|---|---|---|---|---:|---|
| Q01 | How large is the observed order book? | Conditional aggregation | Portfolio | 1 | Compare completed sales with total order coverage. |
| Q02 | How are orders distributed by status? | Window sum | Status | 8 | Shares include incomplete orders. |
| Q03 | What are completed sales and AOV? | SUM and AVG | Portfolio | 1 | AOV excludes freight. |
| Q04 | How many buyers and sellers were active? | Scalar aggregates | Portfolio | 1 | Buyer count uses persistent IDs. |
| Q05 | How heavy is freight and how well do payments reconcile? | Grouping sets | Outcome and total | 5 | Matched includes one-cent differences. |
| Q06 | How much was sold each month? | Date truncation | Month | 23 | Treat sparse 2016 and August 2018 cautiously. |
| Q07 | How did sales vary by quarter? | Date buckets and CASE | quarter | 9 | Do not compare flagged totals to full periods. |
| Q08 | How did sales vary by year? | Date buckets and CASE | year | 3 | Do not compare flagged totals to full periods. |
| Q09 | How did monthly sales grow month over month? | CTE and exact interval join | Matched month | 18 | Growth is undefined for a zero baseline. |
| Q10 | How did monthly sales grow year over year? | CTE and exact interval join | Matched month | 7 | Growth is undefined for a zero baseline. |
| Q11 | How did completed sales accumulate? | Running sum | Month | 23 | Final cumulative value should equal Q03. |
| Q12 | How many customers purchased again? | CTE and FILTER | Portfolio | 1 | Repeat share is bounded by follow-up time. |
| Q13 | How frequently did customers buy? | Two-level grouping | Order frequency | 9 | Counts orders rather than items. |
| Q14 | Which buyers generated the most merchandise sales? | CTE and sorting | Buyer | 20 | High spend can reflect one large order. |
| Q15 | What are each buyer’s RFM metrics? | Window max and date subtraction | Buyer | 93358 | Lower recency means more recent activity. |
| Q16 | Which RFM segments merit attention? | CASE and CTE | Segment | 5 | Heuristic groups for testing, not predicted churn. |
| Q17 | How many acquired buyers return in subsequent months? | Window min, month spine and left join | Cohort × elapsed month | 190 | Zeros are observed inactivity. Later unobserved months are omitted. |
| Q18 | Which categories drive sales? | Dimension join and grouping | Category | 74 | Includes fallback categories. |
| Q19 | Which products lead by sales? | Join and top N | Product | 20 | Check order depth alongside sales. |
| Q20 | What is each category’s sales share? | Window denominator | Category | 74 | Rounded shares may not sum to exactly 100. |
| Q21 | How concentrated are product and category sales? | Grouping sets and cumulative sum | Level × entity | 32290 | Each level has its own denominator. |
| Q22 | Which established categories have the lowest merchandise per order? | HAVING and sorting | Category | 10 | Low average spend does not establish low margin. |
| Q23 | Which buyer states generate sales? | Join and grouping | State | 27 | Uses the address on each order. |
| Q24 | Which cities generate the most sales? | Top N within state-city keys | State and city | 20 | Spelling variants may split city totals. |
| Q25 | How does AOV vary across states? | AVG and join | State | 27 | Use order counts to assess reliability. |
| Q26 | How concentrated are sales by state? | Dense rank and window sum | State | 27 | Equal sales share a rank. |
| Q27 | Which sellers lead merchandise sales? | Grouping and sorting | Seller | 20 | Multi-seller orders count once per participating seller. |
| Q28 | How much does each seller contribute? | Window sum | Seller | 2970 | Line attribution keeps sales additive. |
| Q29 | How many sellers account for 80% of sales? | Cumulative window | Seller | 2970 | Count flagged sellers for the 80% threshold. |
| Q30 | How satisfied are customers on single-seller orders? | Order aggregation and HAVING | Seller | 614 | Order-level feedback cannot isolate seller responsibility. |
| Q31 | How long does delivery take? | AVG and counts | Portfolio | 1 | Durations use elapsed days. |
| Q32 | How often are deliveries early, on time, late or unknown? | Filtered aggregation and window | Delivery class | 4 | All-share and known-share use different denominators. |
| Q33 | Where is late delivery most frequent? | Conditional counts | State | 27 | Check known sample size and missing outcomes. |
| Q34 | Which categories have the highest freight burden? | HAVING and ratio | Category | 10 | Freight is a recorded charge, not product cost. |
| Q35 | How often are orders canceled or unavailable by state? | Boolean averages | State | 27 | Separate rates share a common denominator. |
| Q36 | Which payment methods dominate records and value? | Window percentages | Payment method | 5 | One order may contain several payment records. |
| Q37 | Which installment counts are used? | Grouping and averages | Method × installment count | 28 | A payment record is not an individual installment. |
| Q38 | How many paid orders include vouchers? | Distinct counts and FILTER | Portfolio | 1 | Count each voucher-using order once. |
| Q39 | How are review scores distributed? | Grouping and window percentage | Score | 5 | Orders can have multiple reviews. |
| Q40 | How do review scores relate to delivery timing? | Grouped averages and counts | Delivery class | 4 | Association only. Unrated orders do not enter the score mean. |

## Definitions

- Purchase date drives sales. Use delivered merchandise excluding freight. All statuses remain in operational and payment distributions. AOV is mean delivered merchandise per order. Zero denominators return null.
- Q06–11 use observed purchases. September–December 2016 are sparse, and the final delivered purchase occurred on 29 August 2018. The conservative comparison window is January 2017–July 2018. Q10 pairs January–July across years. Calendar coverage cannot prove collection completeness.
- Q12–17 use customer_unique_id. RFM uses 30 August 2018, one day after the last delivered purchase. Recency is elapsed days, frequency counts orders and monetary is total merchandise in BRL. Recent means at most 90 days. Recent repeat buyers with at least BRL 300 are high-value repeat. Remaining repeat buyers split into recent and dormant. Single buyers split into recent and older. Identical boundary values stay together. These are descriptive thresholds. Q17 uses the first observed delivered month, preserves zero-return months and omits future follow-up.
- Pareto sets include the crossing entity, with identifiers ordering ties. Q22 ranks average merchandise per participating order after 100 orders. Q34 uses the same volume threshold. These are screens for review.
- Q30 averages valid ratings within each delivered order, excludes orders with multiple sellers and requires 30 rated orders. Q40 gives each rated order equal weight. Unknown timing is separate. Customer geography uses observed state and city, without postal imputation.
- Q36–38 use payment records across all statuses. Vouchers are payment instruments. No cost, discount, profit or corporate revenue is inferred. Keep all exports local under Olist’s CC BY-NC-SA 4.0 terms.
