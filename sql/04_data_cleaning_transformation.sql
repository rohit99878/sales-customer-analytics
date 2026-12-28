-- Sales & Customer Analytics
-- 04. Data cleaning and transformation | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Run after 03. This script replaces seven views and preserves the source tables.
-- Findings in comments refer to the original saved run.

-- Objective
--
-- Implement data treatment rules identified during the data quality assessment and prepare
-- reliable analytical datasets for downstream business analysis.
--
-- Scope
--
-- - Missing value treatment
-- - Attribute standardization
-- - Duplicate mapping removal
-- - Promotional data aggregation
-- - Transaction quality flags
-- - Campaign eligibility classification
-- - Analytical dataset preparation
-- - Post-transformation reconciliation
--
-- Transformation Strategy
--
-- - Preserve original Delta tables.
-- - Implement reusable SQL views.
-- - Maintain transaction-level granularity.
-- - Preserve recorded sales and discount values.
-- - Apply business-specific analytical flags.
-- - Validate record counts and financial totals.

-- Set the working catalog and schema

USE CATALOG workspace;
USE SCHEMA retail_analytics;

-- 1. Product Master Cleaning
--
-- Data Quality Findings
--
-- - 15 products have missing classification attributes.
-- - 30,607 products have missing product sizes.
-- - Missing product sizes account for 29.578% of recorded sales.
--
-- Treatment Rules
--
-- - Standardize text attributes by removing unnecessary spaces.
-- - Replace missing classifications with 'Unclassified'.
-- - Replace missing product sizes with 'Unknown'.
-- - Create missing attribute flags for analytical flexibility.
-- - Preserve all original product records.

-- Create a reusable cleaned product master view

CREATE OR REPLACE VIEW vw_products_clean AS

SELECT
    product_id,
    manufacturer_id,

    COALESCE(
        NULLIF(TRIM(department), ''),
        'Unclassified'
    ) AS department,

    TRIM(brand) AS brand,

    COALESCE(
        NULLIF(TRIM(category), ''),
        'Unclassified'
    ) AS category,

    COALESCE(
        NULLIF(TRIM(subcategory), ''),
        'Unclassified'
    ) AS subcategory,

    COALESCE(
        NULLIF(TRIM(product_size), ''),
        'Unknown'
    ) AS product_size,

    CASE
        WHEN NULLIF(TRIM(department), '') IS NULL
          OR NULLIF(TRIM(category), '') IS NULL
          OR NULLIF(TRIM(subcategory), '') IS NULL
        THEN 1
        ELSE 0
    END AS missing_classification_flag,

    CASE
        WHEN NULLIF(TRIM(product_size), '') IS NULL
        THEN 1
        ELSE 0
    END AS missing_size_flag

FROM products;

-- Validate record preservation, uniqueness
-- and missing attribute treatment

SELECT
    COUNT(*) AS total_products,

    COUNT(DISTINCT product_id) AS unique_products,

    SUM(missing_classification_flag)
        AS missing_classifications,

    SUM(missing_size_flag)
        AS missing_product_sizes,

    COUNT_IF(NULLIF(TRIM(department), '') IS NULL)
        AS remaining_missing_departments,

    COUNT_IF(NULLIF(TRIM(category), '') IS NULL)
        AS remaining_missing_categories,

    COUNT_IF(NULLIF(TRIM(subcategory), '') IS NULL)
        AS remaining_missing_subcategories,

    COUNT_IF(NULLIF(TRIM(product_size), '') IS NULL)
        AS remaining_missing_sizes

FROM vw_products_clean;

-- Inspect products affected by cleaning rules

SELECT *
FROM vw_products_clean
WHERE missing_classification_flag = 1
   OR missing_size_flag = 1
ORDER BY
    missing_classification_flag DESC,
    product_id
LIMIT 20;

-- 2. Household Demographics Standardization
--
-- Data Quality Findings
--
-- - Total purchasing households — 2,500
-- - Households with demographic information — 801
-- - Households without demographic information — 1,699
-- - Demographic coverage — 32.04%
--
-- Treatment Rules
--
-- - Create a complete household master using transaction data.
-- - Preserve all purchasing households through a LEFT JOIN.
-- - Standardize demographic attributes.
-- - Represent unavailable attributes as Unknown.
-- - Create a demographic availability flag.

-- Create complete household master with demographic attributes

CREATE OR REPLACE VIEW vw_households_clean AS

WITH purchasing_households AS (
    SELECT DISTINCT
        household_id
    FROM transactions
)

SELECT
    p.household_id,

    COALESCE(
        NULLIF(TRIM(h.age_group), ''),
        'Unknown'
    ) AS age_group,

    COALESCE(
        NULLIF(TRIM(h.marital_status), ''),
        'Unknown'
    ) AS marital_status,

    COALESCE(
        NULLIF(TRIM(h.income_group), ''),
        'Unknown'
    ) AS income_group,

    COALESCE(
        NULLIF(TRIM(h.homeownership_status), ''),
        'Unknown'
    ) AS homeownership_status,

    COALESCE(
        NULLIF(TRIM(h.household_composition), ''),
        'Unknown'
    ) AS household_composition,

    COALESCE(
        NULLIF(TRIM(h.household_size), ''),
        'Unknown'
    ) AS household_size,

    COALESCE(
        NULLIF(TRIM(h.children_category), ''),
        'Unknown'
    ) AS children_category,

    CASE
        WHEN h.household_id IS NOT NULL THEN 1
        ELSE 0
    END AS demographic_available_flag

FROM purchasing_households p

LEFT JOIN household_demographics h
    ON p.household_id = h.household_id;

-- Validate household preservation and demographic coverage

SELECT
    COUNT(*) AS total_households,

    COUNT(DISTINCT household_id)
        AS unique_households,

    COUNT_IF(demographic_available_flag = 1)
        AS demographics_available,

    COUNT_IF(demographic_available_flag = 0)
        AS demographics_unavailable,

    ROUND(
        100.0 * SUM(demographic_available_flag)
        / COUNT(*), 2
    ) AS demographic_coverage_pct,

    COUNT_IF(household_id IS NULL)
        AS missing_household_ids

FROM vw_households_clean;

-- Preview households with and without demographic information

SELECT *
FROM vw_households_clean
ORDER BY household_id
LIMIT 20;

-- Reconcile transaction records and sales after household join

SELECT
    COUNT(*) AS transaction_lines,

    COUNT(DISTINCT t.household_id)
        AS unique_households,

    COUNT_IF(h.household_id IS NULL)
        AS unmatched_transaction_lines,

    SUM(t.sales_value) AS total_sales

FROM transactions t

LEFT JOIN vw_households_clean h
    ON t.household_id = h.household_id;

-- 3. Coupon Product Mapping Deduplication
--
-- Data Quality Findings
--
-- - Original coupon-product mappings — 124,548
-- - Unique coupon-product-campaign combinations — 119,384
-- - Excess duplicate records — 5,164
-- - Duplicate groups — 1,824
-- - Affected campaigns — 8
--
-- Treatment Rules
--
-- - Remove exact duplicate mappings.
-- - Preserve legitimate one-to-many coupon-product relationships.
-- - Validate composite key uniqueness.
-- - Preserve the original source table.

-- Remove exact duplicate coupon-product-campaign mappings

CREATE OR REPLACE VIEW vw_coupon_products_clean AS

SELECT DISTINCT
    coupon_upc,
    product_id,
    campaign_id

FROM coupon_products;

-- Reconcile source and cleaned coupon mappings

WITH source_data AS (
    SELECT
        COUNT(*) AS original_records
    FROM coupon_products
),

cleaned_data AS (
    SELECT
        COUNT(*) AS cleaned_records,

        COUNT(DISTINCT
            coupon_upc,
            product_id,
            campaign_id
        ) AS unique_mappings

    FROM vw_coupon_products_clean
)

SELECT
    s.original_records,
    c.cleaned_records,

    s.original_records - c.cleaned_records
        AS duplicates_removed,

    c.cleaned_records - c.unique_mappings
        AS remaining_duplicates,

    ROUND(
        100.0 * (s.original_records - c.cleaned_records)
        / s.original_records,
        2
    ) AS duplicate_removal_pct,

    CASE
        WHEN c.cleaned_records = c.unique_mappings
         AND c.cleaned_records = 119384
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM source_data s
CROSS JOIN cleaned_data c;

-- Verify that no legitimate coupon mappings were lost

SELECT
    coupon_upc,
    product_id,
    campaign_id
FROM coupon_products

EXCEPT

SELECT
    coupon_upc,
    product_id,
    campaign_id
FROM vw_coupon_products_clean;

-- Verify coupon redemption relationships after deduplication

WITH valid_coupons AS (
    SELECT DISTINCT
        coupon_upc,
        campaign_id
    FROM vw_coupon_products_clean
)

SELECT
    COUNT(*) AS total_redemptions,

    COUNT_IF(v.coupon_upc IS NOT NULL)
        AS matched_redemptions,

    COUNT_IF(v.coupon_upc IS NULL)
        AS unmatched_redemptions

FROM coupon_redemptions r

LEFT JOIN valid_coupons v
    ON r.coupon_upc = v.coupon_upc
    AND r.campaign_id = v.campaign_id;

-- 4. Promotional Data Aggregation
--
-- Data Quality Findings
--
-- - Original promotional records — 36,786,524
-- - Unique product-store-week combinations — 36,771,279
-- - Additional promotional variations — 15,245
-- - Direct joins generated 858 additional transaction lines.
-- - Sales overstatement from direct joins was $1,478.14.
--
-- Transformation Rules
--
-- - Aggregate promotional records at product-store-week level.
-- - Preserve display and mailer activity using binary flags.
-- - Retain the number of original promotional records.
-- - Classify promotional activity by placement type.
-- - Prevent transaction multiplication during joins.
-- - Reconcile transaction counts and recorded sales.

-- Aggregate promotional data at product-store-week grain

CREATE OR REPLACE VIEW vw_promotions_aggregated AS

WITH promotion_summary AS (
    SELECT
        product_id,
        store_id,
        week_number,

        MAX(
            CASE
                WHEN display_code <> '0' THEN 1
                ELSE 0
            END
        ) AS display_flag,

        MAX(
            CASE
                WHEN mailer_code <> '0' THEN 1
                ELSE 0
            END
        ) AS mailer_flag,

        COUNT(*) AS promotion_record_count

    FROM product_promotions

    GROUP BY
        product_id,
        store_id,
        week_number
)

SELECT
    product_id,
    store_id,
    week_number,
    display_flag,
    mailer_flag,
    promotion_record_count,

    CASE
        WHEN display_flag = 1 AND mailer_flag = 1
            THEN 'Display and Mailer'
        WHEN display_flag = 1
            THEN 'Display Only'
        WHEN mailer_flag = 1
            THEN 'Mailer Only'
        ELSE 'Neither'
    END AS promotion_type,

    CASE
        WHEN promotion_record_count > 1 THEN 1
        ELSE 0
    END AS multiple_promotion_flag

FROM promotion_summary;

-- Validate aggregation and composite key uniqueness

SELECT
    SUM(promotion_record_count)
        AS original_records,

    COUNT(*) AS aggregated_records,

    COUNT(DISTINCT product_id, store_id, week_number)
        AS unique_combinations,

    SUM(promotion_record_count) - COUNT(*)
        AS additional_records_consolidated,

    SUM(multiple_promotion_flag)
        AS multiple_promotion_groups,

    COUNT(*) - COUNT(
        DISTINCT product_id, store_id, week_number
    ) AS remaining_duplicate_keys

FROM vw_promotions_aggregated;

-- Examine promotional placement distribution

SELECT
    promotion_type,

    COUNT(*) AS total_records,

    COUNT(DISTINCT product_id)
        AS unique_products,

    COUNT(DISTINCT store_id)
        AS unique_stores,

    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS record_percentage

FROM vw_promotions_aggregated

GROUP BY promotion_type
ORDER BY total_records DESC;

-- Reconcile transactions after joining aggregated promotions

SELECT
    COUNT(*) AS transaction_lines,

    COUNT(DISTINCT t.basket_id)
        AS unique_baskets,

    COUNT_IF(p.product_id IS NULL)
        AS unmatched_transaction_lines,

    COUNT_IF(p.product_id IS NOT NULL)
        AS matched_transaction_lines,

    SUM(t.sales_value) AS total_sales,

    CASE
        WHEN COUNT(*) = 2595732
         AND SUM(t.sales_value) = 8057463.08
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM transactions t

LEFT JOIN vw_promotions_aggregated p
    ON t.product_id = p.product_id
    AND t.store_id = p.store_id
    AND t.week_number = p.week_number;

-- 5. Transaction Cleaning and Business Rule Classification
--
-- Objective
--
-- Prepare transaction-level data for business analysis while preserving original financial
-- values.
--
-- Transformation Rules
--
-- - Preserve all original transaction records.
-- - Identify zero-quantity and zero-sales transactions.
-- - Flag unusual discount values.
-- - Identify retail and coupon discount activity.
-- - Extract transaction hour for hourly analysis.
-- - Classify transaction lines based on business rules.
-- - Identify positive-value purchases for behavioural analysis.

-- Create transaction-level analytical view
-- with business rule and data quality flags

CREATE OR REPLACE VIEW vw_transactions_clean AS

SELECT
    household_id,
    basket_id,
    transaction_day,
    product_id,
    quantity,
    sales_value,
    store_id,
    retail_discount,
    transaction_time,
    week_number,
    coupon_discount,
    coupon_match_discount,

    -- Extract transaction hour
    CAST(FLOOR(transaction_time / 100) AS INT)
        AS transaction_hour,

    -- Data quality flags
    CASE
        WHEN quantity = 0 THEN 1
        ELSE 0
    END AS zero_quantity_flag,

    CASE
        WHEN sales_value = 0 THEN 1
        ELSE 0
    END AS zero_sales_flag,

    CASE
        WHEN retail_discount > 0 THEN 1
        ELSE 0
    END AS positive_discount_flag,

    -- Discount activity flags
    CASE
        WHEN retail_discount < 0 THEN 1
        ELSE 0
    END AS retail_discount_flag,

    CASE
        WHEN coupon_discount < 0
          OR coupon_match_discount < 0
        THEN 1
        ELSE 0
    END AS coupon_discount_flag,

    -- Line-level purchase eligibility
    CASE
        WHEN quantity > 0 AND sales_value > 0
        THEN 1
        ELSE 0
    END AS positive_purchase_flag,

    -- Transaction classification
    CASE
        WHEN quantity = 0 AND sales_value = 0
            THEN 'Zero Quantity and Sales'

        WHEN quantity = 0 AND sales_value > 0
            THEN 'Zero Quantity with Sales'

        WHEN quantity > 0 AND sales_value = 0
            THEN 'Zero Sales with Quantity'

        WHEN quantity > 0 AND sales_value > 0
            THEN 'Positive Purchase'

        ELSE 'Other'
    END AS transaction_type

FROM transactions;

-- Validate business rule flags against
-- previously established data quality findings

SELECT
    COUNT(*) AS total_transaction_lines,

    COUNT(DISTINCT basket_id)
        AS total_baskets,

    COUNT(DISTINCT household_id)
        AS total_households,

    SUM(zero_quantity_flag)
        AS zero_quantity_records,

    SUM(zero_sales_flag)
        AS zero_sales_records,

    SUM(positive_discount_flag)
        AS positive_discount_records,

    SUM(retail_discount_flag)
        AS retail_discount_records,

    SUM(coupon_discount_flag)
        AS coupon_discount_records,

    SUM(positive_purchase_flag)
        AS positive_purchase_records,

    MIN(transaction_hour)
        AS earliest_hour,

    MAX(transaction_hour)
        AS latest_hour,

    SUM(sales_value)
        AS total_sales

FROM vw_transactions_clean;

-- Evaluate transaction classifications
-- and their financial contribution

SELECT
    transaction_type,

    COUNT(*) AS transaction_lines,

    COUNT(DISTINCT basket_id)
        AS unique_baskets,

    COUNT(DISTINCT household_id)
        AS unique_households,

    SUM(sales_value) AS total_sales,

    SUM(retail_discount)
        AS total_retail_discount,

    SUM(coupon_discount)
        AS total_coupon_discount,

    SUM(coupon_match_discount)
        AS total_coupon_match_discount,

    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        4
    ) AS transaction_percentage

FROM vw_transactions_clean

GROUP BY transaction_type
ORDER BY transaction_lines DESC;

-- Ensure transaction transformation preserves
-- all original financial values

WITH original AS (
    SELECT
        COUNT(*) AS records,
        SUM(sales_value) AS sales,
        SUM(retail_discount) AS retail_disc,
        SUM(coupon_discount) AS coupon_disc,
        SUM(coupon_match_discount) AS match_disc
    FROM transactions
),

cleaned AS (
    SELECT
        COUNT(*) AS records,
        SUM(sales_value) AS sales,
        SUM(retail_discount) AS retail_disc,
        SUM(coupon_discount) AS coupon_disc,
        SUM(coupon_match_discount) AS match_disc
    FROM vw_transactions_clean
)

SELECT
    c.records - o.records AS record_difference,

    c.sales - o.sales AS sales_difference,

    c.retail_disc - o.retail_disc
        AS retail_discount_difference,

    c.coupon_disc - o.coupon_disc
        AS coupon_discount_difference,

    c.match_disc - o.match_disc
        AS coupon_match_difference,

    CASE
        WHEN c.records = o.records
         AND c.sales = o.sales
         AND c.retail_disc = o.retail_disc
         AND c.coupon_disc = o.coupon_disc
         AND c.match_disc = o.match_disc
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM original o
CROSS JOIN cleaned c;

-- 6. Campaign Cleaning and Eligibility Classification
--
-- Data Quality Findings
--
-- - Total marketing campaigns — 30
-- - Fully observed campaigns — 29
-- - Partially observed campaigns — 1
-- - Campaign 24 extends eight days beyond the available data.
--
-- Transformation Rules
--
-- - Preserve all original campaigns.
-- - Calculate campaign duration.
-- - Determine available observation days dynamically.
-- - Calculate campaign observation coverage.
-- - Create campaign eligibility flags.
-- - Restrict full-period performance comparisons to completely observed campaigns.

-- Create campaign analytical view
-- with observation coverage and eligibility flags

CREATE OR REPLACE VIEW vw_campaigns_clean AS

WITH observation_period AS (
    SELECT
        MIN(transaction_day) AS observation_start,
        MAX(transaction_day) AS observation_end
    FROM transactions
),

campaign_coverage AS (
    SELECT
        c.campaign_id,
        TRIM(c.campaign_type) AS campaign_type,
        c.start_day,
        c.end_day,

        c.end_day - c.start_day + 1
            AS campaign_duration,

        o.observation_start,
        o.observation_end,

        GREATEST(
            0,
            LEAST(c.end_day, o.observation_end)
            - GREATEST(c.start_day, o.observation_start)
            + 1
        ) AS observed_days

    FROM campaigns c
    CROSS JOIN observation_period o
)

SELECT
    campaign_id,
    campaign_type,
    start_day,
    end_day,
    campaign_duration,
    observation_start,
    observation_end,
    observed_days,

    campaign_duration - observed_days
        AS unobserved_days,

    ROUND(
        100.0 * observed_days / campaign_duration,
        2
    ) AS observation_coverage_pct,

    CASE
        WHEN observed_days = campaign_duration
            THEN 'Complete'
        WHEN observed_days = 0
            THEN 'Unobserved'
        ELSE 'Partial'
    END AS observation_status,

    CASE
        WHEN observed_days = campaign_duration
            THEN 1
        ELSE 0
    END AS campaign_eligible_flag

FROM campaign_coverage;

-- Validate campaign preservation and eligibility

SELECT
    COUNT(*) AS total_campaigns,

    COUNT(DISTINCT campaign_id)
        AS unique_campaigns,

    COUNT_IF(observation_status = 'Complete')
        AS complete_campaigns,

    COUNT_IF(observation_status = 'Partial')
        AS partial_campaigns,

    COUNT_IF(observation_status = 'Unobserved')
        AS unobserved_campaigns,

    SUM(campaign_eligible_flag)
        AS eligible_campaigns,

    SUM(unobserved_days)
        AS total_unobserved_days

FROM vw_campaigns_clean;

-- Review campaigns excluded from
-- full-period performance comparisons

SELECT *
FROM vw_campaigns_clean
WHERE campaign_eligible_flag = 0;

-- Verify campaign assignments after transformation

SELECT
    c.observation_status,

    COUNT(DISTINCT a.campaign_id)
        AS total_campaigns,

    COUNT(*) AS total_assignments,

    COUNT(DISTINCT a.household_id)
        AS unique_households,

    COUNT_IF(c.campaign_id IS NULL)
        AS unmatched_assignments

FROM campaign_assignments a

LEFT JOIN vw_campaigns_clean c
    ON a.campaign_id = c.campaign_id

GROUP BY c.observation_status
ORDER BY total_assignments DESC;

-- 7. Enriched Sales Analytical View
--
-- Objective
--
-- Create a centralized transaction-level analytical view combining sales, product, household
-- and promotional data.
--
-- Business Requirements
--
-- - Preserve transaction-level granularity.
-- - Enrich transactions with product attributes.
-- - Include household demographic information.
-- - Identify promotional activity and coverage.
-- - Classify fuel and selected non-merchandise transactions.
-- - Establish purchase eligibility for behavioural analysis.
-- - Preserve original financial values.
--
-- Expected Grain
--
-- One record per basket-product combination.
--
-- Reconciliation Baseline
--
-- - Transaction lines — 2,595,732
-- - Unique baskets — 276,484
-- - Purchasing households — 2,500
-- - Recorded sales — $8,057,463.08

-- Create centralized analytical sales view

CREATE OR REPLACE VIEW vw_sales_enriched AS

SELECT

    -- Transaction identifiers
    t.household_id,
    t.basket_id,
    t.product_id,
    t.store_id,

    -- Time attributes
    t.transaction_day,
    t.week_number,
    t.transaction_time,
    t.transaction_hour,

    -- Financial attributes
    t.quantity,
    t.sales_value,
    t.retail_discount,
    t.coupon_discount,
    t.coupon_match_discount,

    -- Transaction classification
    t.transaction_type,
    t.zero_quantity_flag,
    t.zero_sales_flag,
    t.positive_discount_flag,
    t.retail_discount_flag,
    t.coupon_discount_flag,
    t.positive_purchase_flag,

    -- Product attributes
    p.manufacturer_id,
    p.department,
    p.brand,
    p.category,
    p.subcategory,
    p.product_size,
    p.missing_classification_flag,
    p.missing_size_flag,

    -- Household attributes
    h.age_group,
    h.marital_status,
    h.income_group,
    h.homeownership_status,
    h.household_composition,
    h.household_size,
    h.children_category,
    h.demographic_available_flag,

    -- Promotional attributes
    pr.display_flag,
    pr.mailer_flag,
    pr.promotion_record_count,
    pr.multiple_promotion_flag,

    COALESCE(
        pr.promotion_type,
        'Unmatched'
    ) AS promotion_type,

    CASE
        WHEN pr.product_id IS NOT NULL THEN 1
        ELSE 0
    END AS promotion_matched_flag,

    -- Identify fuel-related transactions
    CASE
        WHEN UPPER(p.subcategory) LIKE '%GASOLINE%'
          OR UPPER(p.department) = 'KIOSK-GAS'
        THEN 1
        ELSE 0
    END AS fuel_flag,

    -- Identify gift card transactions
    CASE
        WHEN UPPER(p.subcategory) LIKE '%GIFT CARD%'
          OR UPPER(p.category) LIKE '%GIFT CARD%'
        THEN 1
        ELSE 0
    END AS gift_card_flag,

    -- Identify eligible grocery purchases
    CASE
        WHEN t.positive_purchase_flag = 1
         AND p.department = 'GROCERY'
         AND p.category NOT IN (
             'COUPON/MISC ITEMS',
             'MISCELLANEOUS',
             'Unclassified'
         )
        THEN 1
        ELSE 0
    END AS grocery_purchase_flag

FROM vw_transactions_clean t

LEFT JOIN vw_products_clean p
    ON t.product_id = p.product_id

LEFT JOIN vw_households_clean h
    ON t.household_id = h.household_id

LEFT JOIN vw_promotions_aggregated pr
    ON t.product_id = pr.product_id
    AND t.store_id = pr.store_id
    AND t.week_number = pr.week_number;

-- Validate transaction granularity and financial totals

SELECT
    COUNT(*) AS total_transaction_lines,

    COUNT(DISTINCT basket_id, product_id)
        AS unique_transaction_lines,

    COUNT(DISTINCT basket_id)
        AS unique_baskets,

    COUNT(DISTINCT household_id)
        AS unique_households,

    COUNT(DISTINCT product_id)
        AS unique_products,

    COUNT(DISTINCT store_id)
        AS unique_stores,

    SUM(sales_value) AS total_sales,

    COUNT_IF(department IS NULL)
        AS missing_product_matches,

    COUNT_IF(demographic_available_flag IS NULL)
        AS missing_household_matches,

    SUM(promotion_matched_flag)
        AS matched_promotional_lines

FROM vw_sales_enriched;

-- Verify financial integrity after all enrichment joins

WITH original AS (
    SELECT
        COUNT(*) AS records,
        SUM(sales_value) AS sales,
        SUM(retail_discount) AS retail_disc,
        SUM(coupon_discount) AS coupon_disc,
        SUM(coupon_match_discount) AS match_disc
    FROM transactions
),

enriched AS (
    SELECT
        COUNT(*) AS records,
        SUM(sales_value) AS sales,
        SUM(retail_discount) AS retail_disc,
        SUM(coupon_discount) AS coupon_disc,
        SUM(coupon_match_discount) AS match_disc
    FROM vw_sales_enriched
)

SELECT
    e.records - o.records AS record_difference,

    e.sales - o.sales AS sales_difference,

    e.retail_disc - o.retail_disc
        AS retail_discount_difference,

    e.coupon_disc - o.coupon_disc
        AS coupon_discount_difference,

    e.match_disc - o.match_disc
        AS coupon_match_difference,

    CASE
        WHEN e.records = o.records
         AND e.sales = o.sales
         AND e.retail_disc = o.retail_disc
         AND e.coupon_disc = o.coupon_disc
         AND e.match_disc = o.match_disc
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM original o
CROSS JOIN enriched e;

-- Evaluate transaction classification and sales coverage

SELECT
    COUNT(*) AS total_lines,

    SUM(fuel_flag) AS fuel_lines,

    SUM(gift_card_flag) AS gift_card_lines,

    SUM(grocery_purchase_flag)
        AS eligible_grocery_lines,

    SUM(CASE
        WHEN fuel_flag = 1 THEN sales_value
        ELSE 0
    END) AS fuel_sales,

    SUM(CASE
        WHEN gift_card_flag = 1 THEN sales_value
        ELSE 0
    END) AS gift_card_sales,

    SUM(CASE
        WHEN grocery_purchase_flag = 1 THEN sales_value
        ELSE 0
    END) AS eligible_grocery_sales

FROM vw_sales_enriched;

-- Preview enriched transaction-level analytical data

SELECT *
FROM vw_sales_enriched
LIMIT 20;

-- Verify analytical views created within the project schema

SHOW VIEWS IN workspace.retail_analytics;

-- 8. Data Cleaning and Transformation Summary
--
-- Analytical Views Created
--
-- View  |  Business Purpose
-- vw_products_clean  |  Standardized product attributes
-- vw_households_clean  |  Complete household demographic coverage framework
-- vw_coupon_products_clean  |  Deduplicated coupon-product mappings
-- vw_promotions_aggregated  |  Product-store-week promotional information
-- vw_transactions_clean  |  Transaction classification and quality flags
-- vw_campaigns_clean  |  Campaign observation and eligibility classification
-- vw_sales_enriched  |  Centralized transaction-level analytical view
--
-- Transformation Results
--
-- - Preserved all 2,595,732 transaction lines.
-- - Preserved all 2,500 purchasing households.
-- - Standardized 15 missing product classifications.
-- - Standardized 30,607 missing product size attributes.
-- - Removed 5,164 exact duplicate coupon mappings.
-- - Consolidated 15,245 additional promotional variations.
-- - Prevented $1,478.14 in potential sales overstatement.
-- - Identified 29 fully observed marketing campaigns.
-- - Created transaction-level analytical eligibility flags.
--
-- Financial Reconciliation
--
-- Validation Metric  |  Difference
-- Transaction Records  |  0
-- Recorded Sales  |  $0.00
-- Retail Discounts  |  $0.00
-- Coupon Discounts  |  $0.00
-- Coupon Match Discounts  |  $0.00
--
-- Final Analytical Dataset
--
-- Metric  |  Value
-- Transaction Lines  |  2,595,732
-- Shopping Baskets  |  276,484
-- Purchasing Households  |  2,500
-- Purchased Products  |  92,339
-- Stores  |  582
-- Recorded Sales  |  $8,057,463.08
--
-- Conclusion
--
-- The analytical views preserve the original transaction granularity and financial totals
-- while implementing documented data quality and business treatment rules.
--
-- The enriched sales view is ready for downstream business analysis and reporting.
