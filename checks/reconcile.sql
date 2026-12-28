-- Run after notebook 10 in Databricks SQL. Read-only checks against saved results.
USE CATALOG workspace;
USE SCHEMA retail_analytics;

WITH actual AS (
  SELECT 'Sales' AS metric, ROUND(SUM(sales_value),2) AS observed, 4632938.00 AS expected FROM pbi_fact_sales
  UNION ALL SELECT 'Transaction lines',COUNT(*),1474048 FROM pbi_fact_sales
  UNION ALL SELECT 'Recorded baskets',COUNT(DISTINCT basket_id),154998 FROM pbi_fact_sales
  UNION ALL SELECT 'Positive purchase baskets',COUNT(DISTINCT basket_id),154523 FROM pbi_fact_sales WHERE positive_purchase_flag=1 AND household_id IS NOT NULL
  UNION ALL SELECT 'Customer sales',ROUND(SUM(monetary_value),2),4632925.21 FROM pbi_fact_customer_performance
  UNION ALL SELECT 'Household rows',COUNT(*),2477 FROM pbi_fact_customer_performance
  UNION ALL SELECT 'Unique households',COUNT(DISTINCT household_id),2477 FROM pbi_fact_customer_performance
  UNION ALL SELECT 'Previous active',COUNT_IF(previous_frequency>0),2407 FROM pbi_fact_customer_performance
  UNION ALL SELECT 'Retained',COUNT_IF(previous_frequency>0 AND current_frequency>0),2354 FROM pbi_fact_customer_performance
  UNION ALL SELECT 'Champions',COUNT_IF(customer_segment='Champions'),577 FROM pbi_dim_household
  UNION ALL SELECT 'Declining subset',COUNT(*),123 FROM pbi_fact_customer_performance WHERE reengagement_priority IN ('P2 - Severe Deterioration','P3 - Moderate Deterioration')
  UNION ALL SELECT 'P2 and P3 sales change',ROUND(SUM(sales_change),2),-149701.97 FROM pbi_fact_customer_performance WHERE reengagement_priority IN ('P2 - Severe Deterioration','P3 - Moderate Deterioration')
  UNION ALL SELECT 'Campaigns',COUNT(DISTINCT campaign_id),23 FROM pbi_fact_campaign
  UNION ALL SELECT 'Assignments',COUNT(*),6251 FROM pbi_fact_campaign
  UNION ALL SELECT 'Distinct assignments',COUNT(DISTINCT household_id,campaign_id),6251 FROM pbi_fact_campaign
  UNION ALL SELECT 'Targeted households',COUNT(DISTINCT household_id),1517 FROM pbi_fact_campaign
  UNION ALL SELECT 'Redeemed assignments',SUM(redemption_flag),798 FROM pbi_fact_campaign
  UNION ALL SELECT 'Coupon events',SUM(redemption_count),2143 FROM pbi_fact_campaign
  UNION ALL SELECT 'Matched sales',ROUND(SUM(sales_value),2),915978.78 FROM pbi_fact_sales WHERE promotion_matched_flag=1
)
SELECT metric, observed, expected, observed-expected AS difference,
       CASE WHEN observed=expected THEN 'PASS' ELSE 'CHECK' END AS status
FROM actual ORDER BY status,metric;
