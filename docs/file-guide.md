# Source files and verification

The source for each numbered file is its corresponding Databricks export. All 253 SQL statements retain their original order and executable lines. The statistical notebook retains all 25 nonempty Python code cells. Counts below include result tables with headers and zero rows.

| File | Code preserved | Saved result tables |
|---|---:|---:|
| [01 · Environment setup](../sql/01_environment_setup.sql) | 12 SQL statements | 8 |
| [02 · Data loading](../sql/02_data_loading.sql) | 37 SQL statements | 35 |
| [03 · Data quality analysis](../sql/03_data_quality_analysis.sql) | 52 SQL statements | 50 |
| [04 · Data cleaning and transformation](../sql/04_data_cleaning_transformation.sql) | 31 SQL statements | 22 |
| [05 · Sales performance analysis](../sql/05_sales_performance_analysis.sql) | 53 SQL statements | 39 |
| [06 · Customer segmentation and retention](../sql/06_customer_segmentation_retention.sql) | 30 SQL statements | 23 |
| [07 · Market basket analysis](../sql/07_market_basket_analysis.sql) | 10 SQL statements | 4 |
| [08 · Campaign and promotion analysis](../sql/08_campaign_promotion_analysis.sql) | 15 SQL statements | 9 |
| [09 · Statistical analysis](../python/09_statistical_analysis.ipynb) | 25 Python cells | 17 |
| [10 · Power BI reporting views](../sql/10_powerbi_reporting_views.sql) | 13 SQL statements | 4 |

## How the files changed

- 01–02 explain the upload sequence, source mappings and full refresh behavior. The eight expected row counts are tied to this edition.
- 03 documents the direct and corrected promotion joins side by side. Keep the direct join as a diagnostic only.
- 04–08 and 10 use SQL comments for the original notebook objectives, analytical findings and limitations. Stored findings describe the saved run and will not update automatically.
- 09 retains the aggregate statistics, resampling analysis and charts. Notebook metadata, the installation log and three household-level previews were removed from the public copy.
- The optional [reconciliation script](../checks/reconcile.sql) is additional review code. It is separate from the nine converted SQL files and has not been executed on Databricks.

## Evidence from the saved run

All eight load checks in 02 matched expected row counts. In 04 the enriched sales view preserved 2,595,732 rows, $8,057,463.08 in sales and the original discount totals. In 10 all nine sales and dimension checks matched the expected values, all 13 customer and campaign checks passed, and all six relationship checks found zero unmatched rows.

The full observation period and the 52-week reporting period differ. See [metric definitions](validation.md) for the population rules.
