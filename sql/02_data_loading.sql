-- Sales & Customer Analytics
-- 02. Data loading | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Run 01_environment_setup.sql and upload all eight CSV files first.
-- This is a full refresh. Each CREATE OR REPLACE statement replaces the
-- corresponding table in workspace.retail_analytics. Review section 1 first.
-- Each load is followed by a schema inspection, summary checks and a preview.

-- 1. Confirm the destination and inspect existing tables

USE CATALOG workspace;
USE SCHEMA retail_analytics;

SHOW TABLES IN workspace.retail_analytics;

-- 2. Transactions
-- transaction_data.csv -> transactions
-- Each row is a basket line. A basket can contain multiple products.
-- Use BIGINT for basket IDs and fixed-point decimals for monetary values.

CREATE OR REPLACE TABLE transactions
USING DELTA
AS
SELECT
    CAST(household_key AS INT)            AS household_id,
    CAST(BASKET_ID AS BIGINT)             AS basket_id,
    CAST(DAY AS INT)                      AS transaction_day,
    CAST(PRODUCT_ID AS INT)               AS product_id,
    CAST(QUANTITY AS INT)                 AS quantity,
    CAST(SALES_VALUE AS DECIMAL(18,2))    AS sales_value,
    CAST(STORE_ID AS INT)                 AS store_id,
    CAST(RETAIL_DISC AS DECIMAL(18,2))    AS retail_discount,
    CAST(TRANS_TIME AS INT)               AS transaction_time,
    CAST(WEEK_NO AS INT)                  AS week_number,
    CAST(COUPON_DISC AS DECIMAL(18,2))    AS coupon_discount,
    CAST(COUPON_MATCH_DISC AS DECIMAL(18,2))
                                          AS coupon_match_discount
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/transaction_data.csv',
    format => 'csv',
    header => true,
    inferSchema => false,
    mode => 'FAILFAST'
);

DESCRIBE TABLE transactions;

SELECT COUNT(*) AS total_records
FROM transactions;

SELECT *
FROM transactions
LIMIT 10;

-- 3. Products
-- product.csv -> products
-- Compare the row count with distinct product IDs and check for null IDs.

CREATE OR REPLACE TABLE products
USING DELTA
AS
SELECT
    CAST(PRODUCT_ID AS INT)          AS product_id,
    CAST(MANUFACTURER AS INT)        AS manufacturer_id,
    CAST(DEPARTMENT AS STRING)       AS department,
    CAST(BRAND AS STRING)            AS brand,
    CAST(COMMODITY_DESC AS STRING)   AS category,
    CAST(SUB_COMMODITY_DESC AS STRING)
                                     AS subcategory,
    CAST(CURR_SIZE_OF_PRODUCT AS STRING)
                                     AS product_size
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/product.csv',
    format => 'csv',
    header => true,
    inferSchema => false,
    mode => 'FAILFAST'
);

DESCRIBE TABLE products;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_id) AS unique_products,
    COUNT(*) - COUNT(product_id) AS null_product_ids
FROM products;

SELECT *
FROM products
LIMIT 10;

-- 4. Household demographics
-- hh_demographic.csv -> household_demographics
-- Demographic coverage is partial. Keep households without profiles in sales analysis.

CREATE OR REPLACE TABLE household_demographics
USING DELTA
AS
SELECT
    CAST(household_key AS INT)       AS household_id,
    CAST(AGE_DESC AS STRING)         AS age_group,
    CAST(MARITAL_STATUS_CODE AS STRING)
                                      AS marital_status,
    CAST(INCOME_DESC AS STRING)      AS income_group,
    CAST(HOMEOWNER_DESC AS STRING)   AS homeownership_status,
    CAST(HH_COMP_DESC AS STRING)     AS household_composition,
    CAST(HOUSEHOLD_SIZE_DESC AS STRING)
                                      AS household_size,
    CAST(KID_CATEGORY_DESC AS STRING) AS children_category
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/hh_demographic.csv',
    format => 'csv',
    header => true,
    inferSchema => false,
    mode => 'FAILFAST'
);

DESCRIBE TABLE household_demographics;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT household_id) AS unique_households,
    COUNT(*) - COUNT(household_id) AS null_household_ids
FROM household_demographics;

SELECT *
FROM household_demographics
LIMIT 10;

-- 5. Campaigns
-- campaign_desc.csv -> campaigns
-- Check campaign IDs and flag campaigns that end before they start.

CREATE OR REPLACE TABLE campaigns
USING DELTA
AS
SELECT
    CAST(CAMPAIGN AS INT)       AS campaign_id,
    CAST(DESCRIPTION AS STRING) AS campaign_type,
    CAST(START_DAY AS INT)      AS start_day,
    CAST(END_DAY AS INT)        AS end_day
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/campaign_desc.csv',
    format => 'csv',
    header => true,
    inferSchema => false,
    mode => 'FAILFAST'
);

DESCRIBE TABLE campaigns;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT campaign_id) AS unique_campaigns,
    COUNT(*) - COUNT(campaign_id) AS null_campaign_ids,
    COUNT_IF(end_day < start_day) AS invalid_date_ranges
FROM campaigns;

SELECT *
FROM campaigns
ORDER BY start_day
LIMIT 10;

-- 6. Campaign assignments
-- campaign_table.csv -> campaign_assignments
-- A household can receive multiple campaigns. Check the household and campaign pair.

CREATE OR REPLACE TABLE campaign_assignments
USING DELTA
AS
SELECT
    CAST(household_key AS INT)  AS household_id,
    CAST(CAMPAIGN AS INT)       AS campaign_id,
    CAST(DESCRIPTION AS STRING) AS campaign_type
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/campaign_table.csv',
    format => 'csv',
    header => true,
    inferSchema => false,
    mode => 'FAILFAST'
);

DESCRIBE TABLE campaign_assignments;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT household_id, campaign_id)
        AS unique_assignments,
    COUNT_IF(household_id IS NULL)
        AS null_household_ids,
    COUNT_IF(campaign_id IS NULL)
        AS null_campaign_ids
FROM campaign_assignments;

SELECT *
FROM campaign_assignments
ORDER BY household_id, campaign_id
LIMIT 10;

-- 7. Coupon eligibility
-- coupon.csv -> coupon_products
-- Keep coupon codes as text. A coupon may cover multiple products.

CREATE OR REPLACE TABLE coupon_products
USING DELTA
AS
SELECT
    CAST(COUPON_UPC AS STRING) AS coupon_upc,
    CAST(PRODUCT_ID AS INT)    AS product_id,
    CAST(CAMPAIGN AS INT)      AS campaign_id
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/coupon.csv',
    format => 'csv',
    header => true,
    inferSchema => false,
    mode => 'FAILFAST'
);

DESCRIBE TABLE coupon_products;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT coupon_upc) AS unique_coupons,
    COUNT(DISTINCT product_id) AS unique_products,
    COUNT(DISTINCT campaign_id) AS unique_campaigns,
    COUNT(DISTINCT coupon_upc, product_id, campaign_id)
        AS unique_mappings,
    COUNT_IF(
        coupon_upc IS NULL
        OR product_id IS NULL
        OR campaign_id IS NULL
    ) AS missing_keys
FROM coupon_products;

SELECT *
FROM coupon_products
ORDER BY campaign_id, coupon_upc, product_id
LIMIT 10;

-- 8. Coupon redemptions
-- coupon_redempt.csv -> coupon_redemptions
-- Count redemption events separately from assignments with at least one redemption.

CREATE OR REPLACE TABLE coupon_redemptions
USING DELTA
AS
SELECT
    CAST(household_key AS INT) AS household_id,
    CAST(DAY AS INT)           AS redemption_day,
    CAST(COUPON_UPC AS STRING) AS coupon_upc,
    CAST(CAMPAIGN AS INT)      AS campaign_id
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/coupon_redempt.csv',
    format => 'csv',
    header => true,
    inferSchema => false,
    mode => 'FAILFAST'
);

DESCRIBE TABLE coupon_redemptions;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT household_id) AS unique_households,
    COUNT(DISTINCT coupon_upc) AS unique_coupons,
    COUNT(DISTINCT campaign_id) AS unique_campaigns,
    MIN(redemption_day) AS earliest_redemption_day,
    MAX(redemption_day) AS latest_redemption_day,
    COUNT_IF(
        household_id IS NULL
        OR redemption_day IS NULL
        OR coupon_upc IS NULL
        OR campaign_id IS NULL
    ) AS missing_keys
FROM coupon_redemptions;

SELECT *
FROM coupon_redemptions
ORDER BY redemption_day, household_id
LIMIT 10;

-- 9. Product promotions
-- causal_data.csv -> product_promotions
-- Inspect repeated product, store and week combinations before joining to sales.

CREATE OR REPLACE TABLE product_promotions
USING DELTA
AS
SELECT
    CAST(PRODUCT_ID AS INT) AS product_id,
    CAST(STORE_ID AS INT)   AS store_id,
    CAST(WEEK_NO AS INT)    AS week_number,
    CAST(display AS STRING) AS display_code,
    CAST(mailer AS STRING)  AS mailer_code
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/causal_data.csv',
    format => 'csv',
    header => true,
    inferSchema => false,
    mode => 'FAILFAST'
);

DESCRIBE TABLE product_promotions;

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_id) AS unique_products,
    COUNT(DISTINCT store_id) AS unique_stores,
    COUNT(DISTINCT week_number) AS unique_weeks,
    COUNT(DISTINCT product_id, store_id, week_number)
        AS unique_combinations,
    COUNT_IF(
        product_id IS NULL
        OR store_id IS NULL
        OR week_number IS NULL
    ) AS missing_keys
FROM product_promotions;

SELECT *
FROM product_promotions
LIMIT 10;

-- 10. Reconcile the full load
-- Expected counts are fixed for this dataset edition, before filtering to
-- reporting weeks 50-101. The query compares each table with that baseline.
-- Investigate any FAIL result before running 03_data_quality_analysis.sql.

SHOW TABLES IN workspace.retail_analytics;

WITH table_counts AS (

    SELECT 'transactions' AS table_name,
           2595732 AS expected_count,
           COUNT(*) AS actual_count
    FROM transactions

    UNION ALL

    SELECT 'products', 92353, COUNT(*)
    FROM products

    UNION ALL

    SELECT 'household_demographics', 801, COUNT(*)
    FROM household_demographics

    UNION ALL

    SELECT 'campaigns', 30, COUNT(*)
    FROM campaigns

    UNION ALL

    SELECT 'campaign_assignments', 7208, COUNT(*)
    FROM campaign_assignments

    UNION ALL

    SELECT 'coupon_products', 124548, COUNT(*)
    FROM coupon_products

    UNION ALL

    SELECT 'coupon_redemptions', 2318, COUNT(*)
    FROM coupon_redemptions

    UNION ALL

    SELECT 'product_promotions', 36786524, COUNT(*)
    FROM product_promotions
)

SELECT
    table_name,
    expected_count,
    actual_count,
    actual_count - expected_count AS record_difference,
    CASE
        WHEN expected_count = actual_count THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status
FROM table_counts
ORDER BY actual_count DESC;
