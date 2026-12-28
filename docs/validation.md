# Reconciling the report

These results are from the original saved notebook outputs and Power BI screenshots. The SQL comments retain key findings. The Python notebook retains aggregate outputs. The new SQL checks are for a future run against the source data.

## Population and time

The reporting window covers weeks 50–101 (days 342–705). Weeks 50–75 and 76–101 each cover 182 days. The executive cards display 52-week totals and compare the two halves underneath.

| Measure | All recorded sales | Eligible household purchases |
|---|---:|---:|
| Transaction lines | 1,474,048 | 1,462,605 |
| Baskets | 154,998 | 154,523 |
| Households | 2,477 | 2,477 |
| Sales | $4,632,938.00 | $4,632,925.21 |

Script 04 flags purchases with positive quantity and sales value. Household performance in 10 also requires a household ID. The difference is 475 baskets and $12.79. Use the matching population for both sides of each ratio.

## RFM matrix

The [updated report](../images/customers.webp) matches the six segment rows in the saved output of script 06 at the displayed precision. Script 10 supplies the eligible totals. See the [DAX measures](power-bi.md).

| Segment | Households | Recency (days) | Baskets per household | Sales per household | Average basket |
|---|---:|---:|---:|---:|---:|
| Champions | 577 | 1.3 | 136.41 | $4,210.28 | $30.87 |
| High-Value Customers | 414 | 13.7 | 72.25 | $2,902.98 | $40.18 |
| Regular Customers | 510 | 11.8 | 54.76 | $1,079.94 | $19.72 |
| Frequent Low-Spending Customers | 41 | 7.8 | 83.17 | $683.89 | $8.22 |
| Recent Occasional Customers | 170 | 1.8 | 19.76 | $586.35 | $29.68 |
| Occasional Customers | 765 | 53.5 | 14.65 | $422.58 | $28.84 |
| **Total** | **2,477** | **21.8** | **62.38** | **$1,870.38** | **$29.98** |

- Purchase frequency = 154,523 ÷ 2,477 = 62.38.
- Sales per household = $4,632,925.21 ÷ 2,477 = $1,870.38.
- Average basket value = $4,632,925.21 ÷ 154,523 = $29.98.

The executive page retains 62.57 baskets per household and $29.89 per basket because it includes all recorded baskets. Sales per household rounds to $1,870.38 in both populations.

## Three independent reconciliations

- **Sales, script 05.** $2,345,738.44 − $2,287,199.56 = $58,538.88. The household effect of $16,153.88 plus the frequency effect of −$85,102.69 gives the volume effect of −$68,948.81. Adding $127,487.69 from basket value closes the bridge.
- **Retention, script 06.** 2,354 retained + 53 previous-only = 2,407 previously active. Retention is 97.80%. Add the 70 current-only households to the retained group for 2,424 currently active. The household dimension covers 2,500 historical IDs, including 23 outside the reporting population.
- **Marketing, script 08.** 568 + 189 + 41 = 798 redeemed assignments. Divide by 6,251 assignments for 12.77%. A household may receive multiple campaigns and an assignment may generate multiple redemptions. The 2,143 coupon events are a separate count. Mailer only ($502,760.71), display only ($233,233.49) and combined ($179,984.58) sum to $915,978.78.

## Interpretation and quality checks

- Script 10 reports zero unmatched records on all six dimension links. The Power BI uniqueness checks found 2,477 distinct performance IDs and 6,251 distinct household–campaign pairs, each equal to the corresponding row count.
- RFM uses day 705 as the reference date. Champions score at least four on all three measures. The decline metric uses a separate prior-period ranking. Of 482 households with previous sales percentile rank below 0.20 in descending order, the P2/P3 group stayed active, purchased less often and spent at least 25% less. The saved SQL results show 49 severe cases (−$82,746.37) and 74 moderate cases (−$66,955.60), a combined decline of $149,701.97 for 123 households. The full 482-household group had a smaller net decline because other households increased spending.
- Eligible campaigns start on or after day 342 and end by day 705. Redemptions must fall within the assigned campaign window. Matched sales use product, store and week. Missing promotion coverage cannot establish that an item had no promotion.
- Campaign 3 had two redeemed assignments out of 12. Its 16.67% rate has a much smaller base than Campaign 18 with 214 out of 1,133. Compare counts alongside rates.
