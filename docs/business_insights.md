# Retail performance | Evidence for decisions

Harisankar P · Historical Olist data · Brazil · [Query guide](sql_business_analysis.md) · [Action register](business_recommendations.md)

## 1. Can operations handle growth?

Q06–10 · Jan–Jul sales rose from R$2,438,756.43 to R$6,379,548.48. Orders grew 160.78% and AOV 0.31%. **Volume explains most of the 161.59% sales increase.**

Plan peak shifts against weekly order volume. Monitor dispatch backlog and weekly orders.

**Limit.** Two matched windows cannot establish a forecast.

## 2. Which orders need intervention?

Q01–03 · 96,478 of 99,441 orders were delivered. The remaining 2,963 span several statuses. **A single failure queue would mix stalled and closed orders.**

Separate open orders by age from unavailable and cancelled orders. Monitor completion and unresolved order age.

**Limit.** A status snapshot lacks full transitions.

## 3. How often do buyers return quickly?

Q12 and Q17 · 2,801 of 93,358 buyers returned in sample. Of 81,001 with equal next-month follow-up, 389 returned in month one (0.48%). **These rates answer different questions.**

Test opt-in follow-up against a randomized holdout by acquisition month. Monitor month-one return rate and opt-outs.

**Limit.** One purchase does not prove churn.

## 4. Which repeat buyers merit a separate test?

Q16 · 2,190 repeat buyers last purchased over 90 days earlier. Their merchandise total was R$563,538.66. **A longer purchase cycle is possible.**

Test a separate reactivation message against a control. Monitor repeat lift versus holdout.

**Limit.** The 90-day boundary is a business rule.

## 5. Where should availability checks start?

Q18–21 · 18 of 74 categories reached 80% of sales. Health and beauty generated R$1,233,131.72 across 8,647 orders. **A small group supports most merchandise value.**

Review availability and substitution options in those categories. Monitor category sales share and unavailable orders.

**Limit.** Orders span categories. Costs and lost demand are unknown.

## 6. Where is demand concentrated?

Q23 · SP represented 40,501 deliveries and 38.33% of merchandise. **Local disruption could affect a large share of orders.**

Review backup fulfilment capacity in São Paulo. Monitor state share and late rate.

**Limit.** Buyer state does not identify a shipping route.

## 7. How concentrated is supply?

Q27–29 · 533 of 2,970 active sellers reached 80% of sales. The largest ten supplied 13.27%. **Monitoring ten sellers misses much of the volume.**

Monitor the 80% group and assess substitutes by category. Monitor seller concentration and single-seller service.

**Limit.** Concentration does not prove dependency.

## 8. Which region merits a service review?

Q32–33 · AL had 83 late of 393 known deliveries (21.12%) versus 6,510 of 95,097 nationally (6.85%). **AL has a high rate despite its smaller base.**

Sample shipments by promise window and handoff. Compare like routes. Monitor late rate and count.

**Limit.** Carrier responsibility is unobserved.

## 9. Could missing timings affect comparisons?

Q31–32 · 1,381 delivered orders lack reliable timing. Mean duration was 12.62 days, median 10.27. **Long waits pull the mean up and missing events can bias comparisons.**

Audit reversed and missing events before ranking providers. Monitor unknown share and median days.

**Limit.** Valid observations may be selective.

## 10. Where are customer charges heavy?

Q34 · Electronics had R$45,679.16 freight on R$155,043.93 merchandise (29.46%) across 2,517 orders. **Smaller baskets may magnify the ratio.**

Compare packaging options and quotes for similar routes and baskets. Monitor summed freight / summed merchandise.

**Limit.** Customer freight is not carrier cost.

## 11. Which tender should finance monitor first?

Q36–38 · Credit cards supplied 78.34% of payment value. 3,866 orders used R$379,436.87 of vouchers. **Cards dominate value while vouchers need distinct treatment.**

Reconcile card settlements separately and retain split tenders. Monitor unmatched card value and payment mix.

**Limit.** All statuses included. Vouchers do not establish discounts.

## 12. How do ratings vary with timing?

Q40 · 6,357 rated late orders averaged 2.270 stars versus 4.294 across 86,830 rated early orders. **The observed gap is 2.024 stars.**

Pilot proactive delay updates with a control group. Monitor rated-order mean and response share.

**Limit.** Ratings are voluntary. Mix and selection confound causality.

## 13. Which gaps need reconciliation?

Q05 · 303 paired orders outside a one-cent tolerance, 775 without lines and one without payment. **Missing counterparts and paired discrepancies need different queues.**

Investigate the largest absolute paired differences first. Monitor count and amount outside tolerance.

**Limit.** The records do not identify causes.
