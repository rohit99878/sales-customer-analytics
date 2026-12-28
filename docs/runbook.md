# Running the analysis

Use a Databricks workspace with SQL, managed volumes, Delta tables and Python with Spark. Obtain your own authorized copy of dunnhumby’s *The Complete Journey*. The source files and cloud credentials are excluded.

## Load the data

1. Use an isolated schema. Script 02 uses CREATE OR REPLACE TABLE. Script 04 and script 10 replace views. Check existing objects before running.
2. Open the [SQL scripts](../sql/) in Databricks SQL and import [09](../python/09_statistical_analysis.ipynb) into a Databricks Python environment with Spark. Default names are catalog `workspace`, schema `retail_analytics` and volume `raw_data`. If changing them, update all fully qualified references in SQL, Python and the checks.
3. Run the statements in 01 through volume creation. Upload the following CSV files into `/Volumes/workspace/retail_analytics/raw_data/` before running the LIST and READ_FILES cells.

| Source file | Content |
|---|---|
| transaction_data.csv | Basket lines |
| product.csv | Product catalog |
| hh_demographic.csv | Household attributes |
| campaign_desc.csv | Campaign schedule |
| campaign_table.csv | Household assignments |
| coupon.csv | Coupon and product mapping |
| coupon_redempt.csv | Coupon redemptions |
| causal_data.csv | Store, product and week promotion records |

4. Run 02, then 03 to inspect duplicates, missing values, dates and joins. Run 04 to build cleaned views. Verify that promotion aggregation preserves sales and row counts before analyzing the data.

## Analyze and report

| File | Purpose |
|---|---|
| 05 | Sales, growth decomposition, department and product analysis |
| 06 | Recency, frequency and monetary scores, retention and previous-period value |
| 07 | Grocery basket support, confidence and lift |
| 08 | Campaign eligibility, redemptions, spending windows and promotion coverage |
| 09 | Paired household tests, sensitivity analysis and Campaign 18 comparisons |
| 10 | Three fact views, four dimensions and validation queries |

Run each SQL script in statement order within one session to keep its temporary views available. Notebook 09 uses pandas, NumPy, SciPy, Matplotlib and seaborn. Its opening cells install seaborn and restart the Python process. Use a separate development session.

Run [reconcile.sql](../checks/reconcile.sql) after 10. Investigate CHECK rows against the definitions in [validation.md](validation.md). A different dataset edition or reporting period may produce different totals. Save refreshed outputs privately.

For the reporting layer, load the seven pbi_* views into Power BI using an authorized connection or local exports. See [model and measures](power-bi.md). The screenshots are reference images. Recreating the complete interactive report requires the original PBIX or rebuilding the visuals.
