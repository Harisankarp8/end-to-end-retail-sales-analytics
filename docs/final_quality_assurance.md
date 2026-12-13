# Quality review
29 data and 12 PostgreSQL unittest cases passed with zero failures, errors or skips. pip check passed. The source ZIP matched the pinned digest and nine member checks. Ten processed and nine exception outputs matched prior fingerprints. The checks are specific to this snapshot.

## Integrity
Keep line, tender and review grains separate. Compare order-level subtotals after aggregation. Of 99,441 orders, 98,362 matched within one cent including 273 at the boundary. Investigate 303 differences separately from 775 missing item groups and one missing payment. Preserve unmatched locations and unknown products. The 669,215 core rows use ten primary keys and eight foreign keys. The calendar includes nonpurchase dates through 2020. Trim growth to comparable periods.

## Review trail
- Q01–05 reconcile charges and status populations. Q06–11 use comparable periods, explicit window frames and guarded denominators.
- Q12–17 distinguish stable buyers and cohort eligibility. Q18–22 and Q23–26 check category overlap and location grain.
- Q27–30 limit seller rating attribution to eligible single-seller orders. Q31–35 distinguish unknown timing. Q36–38 preserve split tenders. Q39–40 aggregate reviews per order.
- Forty SQL results passed row-count and header comparison. This does not certify every exported value. See [metric checks](final_kpi_validation.md).
- The prior Python analysis generated 20 PNGs. A source notebook omits cell outputs. The portable runner, Excel interpreter override and standalone report builder were reviewed separately from prior executions. A clean-machine rebuild remains open.
- Excel previously passed 13 checks after reopening. SP exclusion returned R$8,153,864.95 and Jan 2017 SP returned 283 orders and R$39,614.74. The original BI year filter showed 43,428 deliveries and reset. Standalone reopen produced a connection error. Retest locally before a live demo. No restore or experimental DAX acceptance is claimed.
