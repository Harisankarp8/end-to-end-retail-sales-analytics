# Metric contracts

Use purchase date. D means delivered. Sum before division. Currency is BRL. Leave undefined ratios blank.

| Metric | Calculation | Scope |
|---|---|---|
| Orders | Count order rows | All statuses |
| Delivered and completion | Count D and divide by all orders | Within date and state |
| Merchandise | Sum D item prices | Exclude freight and tenders |
| Basket | Merchandise / D orders | Whole orders |
| Items | Count line rows | 112,650 all or 110,197 D |
| Delivered buyers | Distinct customer_unique_id with D | customer_id joins addresses |
| Repeat rate | Buyers with ≥2 distinct D orders / delivered buyers | Full sample on original fixed cards |
| Month-one retention | Active next month / acquired | Complete follow-up through July 2018 |
| RFM | Days since last purchase, count and value | 30 August 2018 anchor |
| Active sellers | Distinct sellers on D lines | Several may share an order |
| Category share | D category amount / total D amount | Participating orders overlap |
| Freight burden | Sum D freight / sum D price | Charge to customer |
| Late rate | Late / (early + on time + late) | Calendar dates, exclude unknown |
| Delivery days | Mean or median valid receipt minus purchase | Fractional days, exclude invalid sequences |
| Satisfaction | Average valid order-level mean stars | Rated D orders. Seller comparisons require 30 rated single-seller orders |
| Payments | Sum recorded tender amounts | All statuses |
| Comparable growth | Jan–Jul 2018 / Jan–Jul 2017 minus one | Fixed period |
| Reconciliation | Absolute difference between charge and payment ≤ R$0.01 | Both sides present |
