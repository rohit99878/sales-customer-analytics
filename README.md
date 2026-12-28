# Sales & Customer Analytics

**Why did sales rise while basket count fell?** Across two consecutive 26-week periods, sales grew by **$58,538.88**. Shoppers recorded 2,372 fewer baskets, but the average basket rose from $29.07 to $30.74.

**Rohit Mendhekar** · Databricks SQL · Python (pandas, NumPy, SciPy) · Power BI · DAX

[File guide](docs/file-guide.md) · [Run the analysis](docs/runbook.md) · [Metric definitions and checks](docs/validation.md) · [Business questions](docs/business-requirements.md) · [Data model](images/model.webp)

## 1. What drove growth?

Across weeks 50–101 of dunnhumby’s *The Complete Journey*, 2,477 households generated $4.63M in sales across 154,998 baskets.

| Metric | Weeks 50–75 | Weeks 76–101 | Change |
|---|---:|---:|---:|
| Sales | $2,287,199.56 | $2,345,738.44 | +2.56% |
| Baskets | 78,685 | 76,313 | −3.01% |
| Active households | 2,407 | 2,424 | +0.71% |
| Average basket | $29.07 | $30.74 | +5.75% |

Higher basket value contributed $127,487.69. Changes in household count and shopping frequency together reduced sales by $68,948.81. The executive waterfall groups these two effects under basket volume. The [sales script](sql/05_sales_performance_analysis.sql) separates them.

![Weekly trend, department comparisons and growth decomposition](images/sales.webp)

## 2. Which households merit attention?

The 577 Champions accounted for **52.44% of sales**. Separately, 123 previously high-spending households made fewer purchases and cut spending by at least 25% while remaining active. Their combined spending fell by about **$149,700**.

A first retention test could randomly assign eligible households to an offer or a holdout group and compare subsequent spending per household. The historical decline sets context for that test. It does not estimate recoverable sales.

The RFM matrix uses 154,523 baskets with positive purchases. This gives 62.38 baskets per household and $29.98 per basket. See the [segment reconciliation](docs/validation.md#rfm-matrix) for the difference from executive totals.

![Household retention, segment sales shares and RFM measures](images/customers.webp)

## 3. Which campaigns saw the most redemptions?

| Type | Campaigns | Assignments | Redeemed assignments | Rate |
|---|---:|---:|---:|---:|
| A | 3 | 3,286 | 568 | 17.29% |
| B | 16 | 2,420 | 189 | 7.81% |
| C | 4 | 545 | 41 | 7.52% |
| **All** | **23** | **6,251** | **798** | **12.77%** |

Type A had the highest observed redemption rate. For Campaign 18, redeemers already spent $216.03 more on average than non-redeemers before the campaign. This baseline difference makes a causal interpretation unreliable. Compare similar audiences or use a randomized holdout before expanding the offer.

Promotion matching is a separate analysis. Sales lines worth $915,978.78 matched a product, store and week in promotion records. This figure measures matched sales, not incremental revenue.

![Campaign response and promotion coverage](images/marketing.webp)

## 4. Did households change how often they shopped?

The [statistical analysis](python/09_statistical_analysis.ipynb) compared the same 2,354 retained households across periods. They recorded 1.14 fewer baskets per household on average (adjusted p = 0.030, small effect). Fewer additional baskets on the same day accounted for 63.25% of the net decline. Changes in distinct purchase days and mean spending were inconclusive after adjustment. Basket counts alone cannot tell us how often customers visited.

## 5. What could the merchandising team test?

[Basket analysis](sql/07_market_basket_analysis.sql) found bread and milk together in 17,751 grocery baskets, with lift of 1.59. Cat food and cat litter had much higher lift (13.60) but appeared together in only 761 baskets. Choose a test based on both reach and affinity. The query requires at least 500 shared baskets.

## Project files

- [Nine SQL scripts](sql/) and [one Python notebook](python/09_statistical_analysis.ipynb) cover ingestion, validation, cleaning, analysis, statistical tests and seven reporting views.
- [SQL checks](checks/reconcile.sql) compare refreshed reporting views against the saved study results.
- [Power BI notes](docs/power-bi.md) explain the model, filter behavior and selected DAX measures.

The repository includes screenshots and source code. The Python notebook retains aggregate results and four figures. Raw data, individual household previews, the interactive PBIX and installation logs are excluded. Rerunning the preview cells will regenerate samples. Review them before sharing.
