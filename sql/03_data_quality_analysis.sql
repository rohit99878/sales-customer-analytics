-- Sales & Customer Analytics
-- 03. Data quality analysis | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Run after 02_data_loading.sql in the same catalog and schema.
-- This read-only audit covers all eight source tables and all 711 days.
-- The dashboard uses a narrower window of weeks 50-101.
-- Results in comments come from the original Databricks run. Compare them
-- with fresh query results if the input files change.
--
-- 0. Establish the baseline
-- Use the transaction count and sales total as controls for subsequent joins.

-- Set the working catalog and schema
USE CATALOG workspace;
USE SCHEMA retail_analytics;

-- Establish baseline metrics before data transformation
SELECT
    COUNT(*) AS total_transaction_lines,
    COUNT(DISTINCT basket_id) AS total_baskets,
    COUNT(DISTINCT household_id) AS total_households,
    COUNT(DISTINCT product_id) AS total_products,
    COUNT(DISTINCT store_id) AS total_stores,
    MIN(transaction_day) AS first_transaction_day,
    MAX(transaction_day) AS last_transaction_day,
    MIN(week_number) AS first_week,
    MAX(week_number) AS last_week,
    SUM(sales_value) AS total_sales
FROM transactions;

-- 1. Missing values across all eight tables
-- Check keys, financial fields and descriptive attributes separately.
-- A missing product description and a missing join key have different effects.

-- Check missing values across all transaction columns

SELECT
    COUNT(*) AS total_records,
    COUNT_IF(household_id IS NULL) AS household_id_nulls,
    COUNT_IF(basket_id IS NULL) AS basket_id_nulls,
    COUNT_IF(transaction_day IS NULL) AS transaction_day_nulls,
    COUNT_IF(product_id IS NULL) AS product_id_nulls,
    COUNT_IF(quantity IS NULL) AS quantity_nulls,
    COUNT_IF(sales_value IS NULL) AS sales_value_nulls,
    COUNT_IF(store_id IS NULL) AS store_id_nulls,
    COUNT_IF(retail_discount IS NULL) AS retail_discount_nulls,
    COUNT_IF(transaction_time IS NULL) AS transaction_time_nulls,
    COUNT_IF(week_number IS NULL) AS week_number_nulls,
    COUNT_IF(coupon_discount IS NULL) AS coupon_discount_nulls,
    COUNT_IF(coupon_match_discount IS NULL)
        AS coupon_match_discount_nulls
FROM transactions;

-- Check missing and blank product attributes

SELECT
    COUNT(*) AS total_records,
    COUNT_IF(product_id IS NULL) AS product_id_nulls,
    COUNT_IF(manufacturer_id IS NULL) AS manufacturer_id_nulls,
    COUNT_IF(NULLIF(TRIM(department), '') IS NULL)
        AS department_missing,
    COUNT_IF(NULLIF(TRIM(brand), '') IS NULL)
        AS brand_missing,
    COUNT_IF(NULLIF(TRIM(category), '') IS NULL)
        AS category_missing,
    COUNT_IF(NULLIF(TRIM(subcategory), '') IS NULL)
        AS subcategory_missing,
    COUNT_IF(NULLIF(TRIM(product_size), '') IS NULL)
        AS product_size_missing
FROM products;

-- Check missing and blank demographic attributes

SELECT
    COUNT(*) AS total_records,
    COUNT_IF(household_id IS NULL) AS household_id_nulls,
    COUNT_IF(NULLIF(TRIM(age_group), '') IS NULL)
        AS age_group_missing,
    COUNT_IF(NULLIF(TRIM(marital_status), '') IS NULL)
        AS marital_status_missing,
    COUNT_IF(NULLIF(TRIM(income_group), '') IS NULL)
        AS income_group_missing,
    COUNT_IF(NULLIF(TRIM(homeownership_status), '') IS NULL)
        AS homeownership_missing,
    COUNT_IF(NULLIF(TRIM(household_composition), '') IS NULL)
        AS household_composition_missing,
    COUNT_IF(NULLIF(TRIM(household_size), '') IS NULL)
        AS household_size_missing,
    COUNT_IF(NULLIF(TRIM(children_category), '') IS NULL)
        AS children_category_missing
FROM household_demographics;

-- Check missing campaign attributes

SELECT
    COUNT(*) AS total_records,
    COUNT_IF(campaign_id IS NULL) AS campaign_id_nulls,
    COUNT_IF(NULLIF(TRIM(campaign_type), '') IS NULL)
        AS campaign_type_missing,
    COUNT_IF(start_day IS NULL) AS start_day_nulls,
    COUNT_IF(end_day IS NULL) AS end_day_nulls
FROM campaigns;

-- Check missing campaign assignment attributes

SELECT
    COUNT(*) AS total_records,
    COUNT_IF(household_id IS NULL) AS household_id_nulls,
    COUNT_IF(campaign_id IS NULL) AS campaign_id_nulls,
    COUNT_IF(NULLIF(TRIM(campaign_type), '') IS NULL)
        AS campaign_type_missing
FROM campaign_assignments;

-- Check missing coupon-product mapping attributes

SELECT
    COUNT(*) AS total_records,
    COUNT_IF(NULLIF(TRIM(coupon_upc), '') IS NULL)
        AS coupon_upc_missing,
    COUNT_IF(product_id IS NULL) AS product_id_nulls,
    COUNT_IF(campaign_id IS NULL) AS campaign_id_nulls
FROM coupon_products;

-- Check missing coupon redemption attributes

SELECT
    COUNT(*) AS total_records,
    COUNT_IF(household_id IS NULL) AS household_id_nulls,
    COUNT_IF(redemption_day IS NULL) AS redemption_day_nulls,
    COUNT_IF(NULLIF(TRIM(coupon_upc), '') IS NULL)
        AS coupon_upc_missing,
    COUNT_IF(campaign_id IS NULL) AS campaign_id_nulls
FROM coupon_redemptions;

-- Check missing promotional attributes

SELECT
    COUNT(*) AS total_records,
    COUNT_IF(product_id IS NULL) AS product_id_nulls,
    COUNT_IF(store_id IS NULL) AS store_id_nulls,
    COUNT_IF(week_number IS NULL) AS week_number_nulls,
    COUNT_IF(NULLIF(TRIM(display_code), '') IS NULL)
        AS display_code_missing,
    COUNT_IF(NULLIF(TRIM(mailer_code), '') IS NULL)
        AS mailer_code_missing
FROM product_promotions;

-- 2. Sales exposure from missing product attributes
-- Measure the number of affected baskets and the value of sales before
-- deciding whether a missing classification warrants excluding a record.

-- Calculate missing value percentages for product attributes

SELECT
    COUNT(*) AS total_products,

    ROUND(
        100.0 * COUNT_IF(NULLIF(TRIM(department), '') IS NULL)
        / COUNT(*), 3
    ) AS department_missing_pct,

    ROUND(
        100.0 * COUNT_IF(NULLIF(TRIM(category), '') IS NULL)
        / COUNT(*), 3
    ) AS category_missing_pct,

    ROUND(
        100.0 * COUNT_IF(NULLIF(TRIM(subcategory), '') IS NULL)
        / COUNT(*), 3
    ) AS subcategory_missing_pct,

    ROUND(
        100.0 * COUNT_IF(NULLIF(TRIM(product_size), '') IS NULL)
        / COUNT(*), 3
    ) AS product_size_missing_pct

FROM products;

-- Identify products with missing classification attributes

SELECT
    product_id,
    manufacturer_id,
    department,
    brand,
    category,
    subcategory,
    product_size
FROM products
WHERE NULLIF(TRIM(department), '') IS NULL
   OR NULLIF(TRIM(category), '') IS NULL
   OR NULLIF(TRIM(subcategory), '') IS NULL
ORDER BY product_id;

-- Measure sales associated with missing product classifications

WITH affected_products AS (
    SELECT DISTINCT product_id
    FROM products
    WHERE NULLIF(TRIM(department), '') IS NULL
       OR NULLIF(TRIM(category), '') IS NULL
       OR NULLIF(TRIM(subcategory), '') IS NULL
)

SELECT
    COUNT(DISTINCT a.product_id) AS affected_products,
    COUNT(t.product_id) AS affected_transaction_lines,
    COUNT(DISTINCT t.basket_id) AS affected_baskets,
    COALESCE(SUM(t.sales_value), 0) AS affected_sales,
    ROUND(
        COALESCE(SUM(t.sales_value), 0) * 100.0 /
        (SELECT SUM(sales_value) FROM transactions),
        4
    ) AS affected_sales_pct
FROM affected_products a
LEFT JOIN transactions t
    ON a.product_id = t.product_id;

-- Measure sales associated with missing product sizes

WITH affected_products AS (
    SELECT DISTINCT product_id
    FROM products
    WHERE NULLIF(TRIM(product_size), '') IS NULL
)

SELECT
    COUNT(DISTINCT a.product_id) AS affected_products,
    COUNT(t.product_id) AS affected_transaction_lines,
    COUNT(DISTINCT t.basket_id) AS affected_baskets,
    COALESCE(SUM(t.sales_value), 0) AS affected_sales,
    ROUND(
        COALESCE(SUM(t.sales_value), 0) * 100.0 /
        (SELECT SUM(sales_value) FROM transactions),
        4
    ) AS affected_sales_pct
FROM affected_products a
LEFT JOIN transactions t
    ON a.product_id = t.product_id;

-- Investigate transaction behaviour for products
-- with missing classification attributes

SELECT
    p.product_id,
    p.manufacturer_id,
    p.brand,
    COUNT(*) AS transaction_lines,
    COUNT(DISTINCT t.basket_id) AS total_baskets,
    SUM(t.quantity) AS total_quantity,
    SUM(t.sales_value) AS total_sales,
    MIN(t.sales_value) AS minimum_sales,
    MAX(t.sales_value) AS maximum_sales,
    SUM(t.retail_discount) AS retail_discount,
    SUM(t.coupon_discount) AS coupon_discount,
    SUM(t.coupon_match_discount) AS coupon_match_discount,
    COUNT_IF(t.sales_value = 0) AS zero_sales_records,
    COUNT_IF(t.sales_value < 0) AS negative_sales_records
FROM transactions t
INNER JOIN products p
    ON t.product_id = p.product_id
WHERE NULLIF(TRIM(p.department), '') IS NULL
   OR NULLIF(TRIM(p.category), '') IS NULL
   OR NULLIF(TRIM(p.subcategory), '') IS NULL
GROUP BY
    p.product_id,
    p.manufacturer_id,
    p.brand
ORDER BY transaction_lines DESC;

-- Findings and treatment
-- The 15 products missing department, category and subcategory appeared on
-- 7,839 lines in 7,392 baskets. They recorded zero sales and -$10,306.04 in
-- coupon discounts. Their precise business purpose is unknown.
-- Keep the lines and label missing classifications 'Unclassified'.
--
-- Missing size affected 30,607 products (33.141%) and 466,746 lines worth
-- $2,383,238.51 (29.578% of recorded sales). Label missing sizes 'Unknown'.
-- Use known sizes for size comparisons and disclose the coverage gap.

-- 3. Key uniqueness and duplicate records
-- Test each table at its expected level of detail. A repeated business key
-- can indicate either a duplicate row or a distinct promotion.

-- Validate transaction granularity at basket-product level

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT basket_id, product_id)
        AS unique_combinations,
    COUNT(*) - COUNT(DISTINCT basket_id, product_id)
        AS excess_records
FROM transactions;

-- Validate product ID uniqueness

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_id) AS unique_products,
    COUNT(*) - COUNT(DISTINCT product_id)
        AS duplicate_records
FROM products;

-- Validate household ID uniqueness

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT household_id) AS unique_households,
    COUNT(*) - COUNT(DISTINCT household_id)
        AS duplicate_records
FROM household_demographics;

-- Validate campaign ID uniqueness

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT campaign_id) AS unique_campaigns,
    COUNT(*) - COUNT(DISTINCT campaign_id)
        AS duplicate_records
FROM campaigns;

-- Validate household-campaign assignment uniqueness

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT household_id, campaign_id)
        AS unique_assignments,
    COUNT(*) - COUNT(DISTINCT household_id, campaign_id)
        AS excess_records
FROM campaign_assignments;

-- Validate coupon-product-campaign mapping uniqueness

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT coupon_upc, product_id, campaign_id)
        AS unique_mappings,
    COUNT(*) - COUNT(
        DISTINCT coupon_upc, product_id, campaign_id
    ) AS excess_records
FROM coupon_products;

-- Identify repeated household-coupon redemption combinations

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT
        household_id,
        coupon_upc,
        campaign_id,
        redemption_day
    ) AS unique_redemptions,
    COUNT(*) - COUNT(DISTINCT
        household_id,
        coupon_upc,
        campaign_id,
        redemption_day
    ) AS excess_records
FROM coupon_redemptions;

-- Validate product-store-week promotional granularity

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT product_id, store_id, week_number)
        AS unique_combinations,
    COUNT(*) - COUNT(
        DISTINCT product_id, store_id, week_number
    ) AS excess_records
FROM product_promotions;

-- 3.1 Investigate repeated keys
-- Check whether rows sharing a key carry different display or mailer codes.
-- Deduplicating by key alone could discard valid promotional information.

-- Identify repeated coupon-product-campaign mappings

SELECT
    coupon_upc,
    product_id,
    campaign_id,
    COUNT(*) AS occurrence_count
FROM coupon_products
GROUP BY
    coupon_upc,
    product_id,
    campaign_id
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC
LIMIT 20;

-- Measure the extent of coupon mapping duplication

WITH duplicate_mappings AS (
    SELECT
        coupon_upc,
        product_id,
        campaign_id,
        COUNT(*) AS occurrence_count
    FROM coupon_products
    GROUP BY
        coupon_upc,
        product_id,
        campaign_id
    HAVING COUNT(*) > 1
)

SELECT
    COUNT(*) AS duplicate_groups,
    SUM(occurrence_count) AS total_affected_records,
    SUM(occurrence_count - 1) AS excess_records,
    MAX(occurrence_count) AS maximum_occurrences,
    COUNT(DISTINCT coupon_upc) AS affected_coupons,
    COUNT(DISTINCT campaign_id) AS affected_campaigns
FROM duplicate_mappings;

-- Inspect repeated product-store-week combinations

SELECT
    product_id,
    store_id,
    week_number,
    COUNT(*) AS occurrence_count,
    COLLECT_SET(display_code) AS display_codes,
    COLLECT_SET(mailer_code) AS mailer_codes
FROM product_promotions
GROUP BY
    product_id,
    store_id,
    week_number
HAVING COUNT(*) > 1
ORDER BY occurrence_count DESC
LIMIT 20;

-- Classify repeated promotional records

WITH promotion_analysis AS (
    SELECT
        product_id,
        store_id,
        week_number,
        COUNT(*) AS total_records,
        COUNT(DISTINCT display_code, mailer_code)
            AS unique_promotion_types
    FROM product_promotions
    GROUP BY
        product_id,
        store_id,
        week_number
    HAVING COUNT(*) > 1
)

SELECT
    COUNT(*) AS repeated_key_groups,

    SUM(total_records - 1)
        AS total_excess_records,

    SUM(total_records - unique_promotion_types)
        AS exact_duplicate_records,

    SUM(unique_promotion_types - 1)
        AS additional_promotion_variations,

    COUNT_IF(unique_promotion_types > 1)
        AS groups_with_multiple_promotions

FROM promotion_analysis;

-- 3.2 Measure the effect of a direct promotion join
-- This diagnostic deliberately joins the unaggregated promotion data.
-- Compare the result with 2,595,732 lines and $8,057,463.08 in recorded sales.
-- Do not use this direct join for reporting.

-- Quantify record multiplication and sales inflation
-- caused by repeated promotional business keys

WITH baseline AS (
    SELECT
        COUNT(*) AS original_records,
        SUM(sales_value) AS original_sales
    FROM transactions
),

joined_data AS (
    SELECT
        COUNT(*) AS joined_records,
        SUM(t.sales_value) AS joined_sales
    FROM transactions t
    LEFT JOIN product_promotions p
        ON t.product_id = p.product_id
        AND t.store_id = p.store_id
        AND t.week_number = p.week_number
)

SELECT
    b.original_records,
    j.joined_records,

    j.joined_records - b.original_records
        AS additional_records,

    b.original_sales,
    j.joined_sales,

    j.joined_sales - b.original_sales
        AS sales_difference,

    ROUND(
        (j.joined_sales - b.original_sales)
        * 100.0 / b.original_sales, 4
    ) AS sales_difference_pct

FROM baseline b
CROSS JOIN joined_data j;

-- Identify promotional combinations with the
-- highest potential sales overstatement

WITH repeated_promotions AS (
    SELECT
        product_id,
        store_id,
        week_number,
        COUNT(*) AS promotion_count
    FROM product_promotions
    GROUP BY
        product_id,
        store_id,
        week_number
    HAVING COUNT(*) > 1
)

SELECT
    t.product_id,
    t.store_id,
    t.week_number,
    p.promotion_count,

    COUNT(*) AS transaction_lines,

    SUM(t.sales_value) AS actual_sales,

    SUM(t.sales_value) * p.promotion_count
        AS duplicated_join_sales,

    SUM(t.sales_value) * (p.promotion_count - 1)
        AS sales_overstatement

FROM transactions t
INNER JOIN repeated_promotions p
    ON t.product_id = p.product_id
    AND t.store_id = p.store_id
    AND t.week_number = p.week_number

GROUP BY
    t.product_id,
    t.store_id,
    t.week_number,
    p.promotion_count

ORDER BY sales_overstatement DESC
LIMIT 20;

-- 3.3 Reconcile the corrected join
-- The direct join produced 2,596,590 rows and $8,058,941.22 in sales.
-- That is 858 extra lines and a $1,478.14 overstatement (0.0183%).
-- Sales doubled for some individual product, store and week combinations.
--
-- Group promotions by product, store and week before joining. Separate
-- display and mailer flags preserve both types when they occur together.

-- Aggregate promotions to the required business grain
-- and reconcile transaction counts and sales

WITH aggregated_promotions AS (
    SELECT
        product_id,
        store_id,
        week_number,

        MAX(
            CASE WHEN display_code <> '0'
                 THEN 1 ELSE 0 END
        ) AS display_flag,

        MAX(
            CASE WHEN mailer_code <> '0'
                 THEN 1 ELSE 0 END
        ) AS mailer_flag,

        COUNT(*) AS promotion_count

    FROM product_promotions

    GROUP BY
        product_id,
        store_id,
        week_number
),

baseline AS (
    SELECT
        COUNT(*) AS original_records,
        SUM(sales_value) AS original_sales
    FROM transactions
),

corrected_join AS (
    SELECT
        COUNT(*) AS corrected_records,
        SUM(t.sales_value) AS corrected_sales,
        COUNT_IF(p.product_id IS NULL)
            AS unmatched_transaction_lines,
        COUNT_IF(p.promotion_count > 1)
            AS multiple_promotion_lines
    FROM transactions t

    LEFT JOIN aggregated_promotions p
        ON t.product_id = p.product_id
        AND t.store_id = p.store_id
        AND t.week_number = p.week_number
)

SELECT
    b.original_records,
    c.corrected_records,

    c.corrected_records - b.original_records
        AS record_difference,

    b.original_sales,
    c.corrected_sales,

    c.corrected_sales - b.original_sales
        AS sales_difference,

    c.unmatched_transaction_lines,
    c.multiple_promotion_lines,

    CASE
        WHEN b.original_records = c.corrected_records
         AND b.original_sales = c.corrected_sales
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM baseline b
CROSS JOIN corrected_join c;

-- Saved result: PASS
-- The corrected join returned 2,595,732 lines and $8,057,463.08 in sales.
-- Differences from the baseline were zero rows and $0.00.
-- Of those lines, 563,774 (21.72%) matched a promotion record and 2,031,958
-- had no match. A missing match does not establish that no promotion ran.

-- 4. Referential integrity and demographic coverage
-- Look for unmatched keys on each relationship. Measure how much of the
-- purchasing population would be excluded by requiring a demographic record.

-- Identify transactions without matching product records

SELECT
    COUNT(*) AS total_transaction_lines,

    COUNT_IF(p.product_id IS NULL)
        AS unmatched_transaction_lines,

    COUNT(DISTINCT CASE
        WHEN p.product_id IS NULL
        THEN t.product_id
    END) AS unmatched_products,

    COALESCE(
        SUM(CASE
            WHEN p.product_id IS NULL
            THEN t.sales_value
        END), 0
    ) AS unmatched_sales

FROM transactions t
LEFT JOIN products p
    ON t.product_id = p.product_id;

-- Assess demographic coverage and associated sales

SELECT
    CASE
        WHEN h.household_id IS NULL
        THEN 'Demographics Unavailable'
        ELSE 'Demographics Available'
    END AS demographic_status,

    COUNT(DISTINCT t.household_id) AS households,
    COUNT(*) AS transaction_lines,
    SUM(t.sales_value) AS total_sales,

    ROUND(
        100.0 * SUM(t.sales_value)
        / SUM(SUM(t.sales_value)) OVER (), 2
    ) AS sales_contribution_pct

FROM transactions t
LEFT JOIN household_demographics h
    ON t.household_id = h.household_id

GROUP BY 1;

-- Identify assignments without matching campaign records

SELECT
    COUNT(*) AS total_assignments,

    COUNT_IF(c.campaign_id IS NULL)
        AS unmatched_campaigns,

    COUNT_IF(a.campaign_type <> c.campaign_type)
        AS campaign_type_mismatches

FROM campaign_assignments a
LEFT JOIN campaigns c
    ON a.campaign_id = c.campaign_id;

-- Validate coupon relationships with products and campaigns

SELECT
    COUNT(*) AS total_mappings,

    COUNT_IF(p.product_id IS NULL)
        AS unmatched_product_mappings,

    COUNT_IF(c.campaign_id IS NULL)
        AS unmatched_campaign_mappings

FROM coupon_products cp
LEFT JOIN products p
    ON cp.product_id = p.product_id

LEFT JOIN campaigns c
    ON cp.campaign_id = c.campaign_id;

-- Validate coupon redemptions against eligible coupons
-- and household campaign assignments

WITH valid_coupons AS (
    SELECT DISTINCT
        coupon_upc,
        campaign_id
    FROM coupon_products
)

SELECT
    COUNT(*) AS total_redemptions,

    COUNT_IF(v.coupon_upc IS NULL)
        AS unmatched_coupons,

    COUNT_IF(a.household_id IS NULL)
        AS unassigned_redemptions

FROM coupon_redemptions r

LEFT JOIN valid_coupons v
    ON r.coupon_upc = v.coupon_upc
    AND r.campaign_id = v.campaign_id

LEFT JOIN campaign_assignments a
    ON r.household_id = a.household_id
    AND r.campaign_id = a.campaign_id;

-- Validate promotional records against product master

SELECT
    COUNT(*) AS total_promotion_records,

    COUNT_IF(p.product_id IS NULL)
        AS unmatched_promotion_records,

    COUNT(DISTINCT CASE
        WHEN p.product_id IS NULL
        THEN pp.product_id
    END) AS unmatched_product_ids

FROM product_promotions pp
LEFT JOIN products p
    ON pp.product_id = p.product_id;

-- Findings and treatment
-- The tested product, campaign, coupon and assignment links had no unmatched
-- records. Campaign types agreed across assignments and campaign details.
--
-- Only 801 households (32.04%) had demographic profiles. They accounted for
-- 55.82% of sales and averaged $5,615.13 per household. The 1,699 households
-- without profiles accounted for 44.18% and averaged $2,095.20.
-- The 2.68-fold difference suggests possible selection bias. Retain households
-- with a left join and flag unavailable attributes for demographic analysis.

-- 5. Business rules and observation windows
-- Check quantities, sales, discount signs, time codes and campaign dates.
-- Separate invalid dates from campaigns observed for only part of their run.

-- Identify unusual quantity and sales combinations

SELECT
    COUNT(*) AS total_records,

    COUNT_IF(quantity < 0)
        AS negative_quantity,

    COUNT_IF(quantity = 0)
        AS zero_quantity,

    COUNT_IF(sales_value < 0)
        AS negative_sales,

    COUNT_IF(sales_value = 0)
        AS zero_sales,

    COUNT_IF(quantity = 0 AND sales_value = 0)
        AS zero_quantity_zero_sales,

    COUNT_IF(quantity = 0 AND sales_value > 0)
        AS zero_quantity_positive_sales,

    COUNT_IF(quantity > 0 AND sales_value = 0)
        AS positive_quantity_zero_sales,

    MIN(quantity) AS minimum_quantity,
    MAX(quantity) AS maximum_quantity,

    MIN(sales_value) AS minimum_sales,
    MAX(sales_value) AS maximum_sales

FROM transactions;

-- Validate discount signs and distributions

SELECT
    COUNT(*) AS total_records,

    COUNT_IF(retail_discount > 0)
        AS positive_retail_discounts,

    COUNT_IF(coupon_discount > 0)
        AS positive_coupon_discounts,

    COUNT_IF(coupon_match_discount > 0)
        AS positive_coupon_match_discounts,

    MIN(retail_discount) AS minimum_retail_discount,
    MAX(retail_discount) AS maximum_retail_discount,

    MIN(coupon_discount) AS minimum_coupon_discount,
    MAX(coupon_discount) AS maximum_coupon_discount,

    MIN(coupon_match_discount) AS minimum_match_discount,
    MAX(coupon_match_discount) AS maximum_match_discount

FROM transactions;

-- Validate transaction time using HHMM format

SELECT
    COUNT(*) AS total_records,

    MIN(transaction_time) AS earliest_time,
    MAX(transaction_time) AS latest_time,

    COUNT_IF(transaction_time < 0)
        AS negative_time,

    COUNT_IF(transaction_time > 2359)
        AS time_above_2359,

    COUNT_IF(MOD(transaction_time, 100) >= 60)
        AS invalid_minutes,

    COUNT_IF(
        transaction_time < 0
        OR transaction_time > 2359
        OR MOD(transaction_time, 100) >= 60
    ) AS total_invalid_times

FROM transactions;

-- Validate transaction day and week relationships

SELECT
    COUNT(DISTINCT transaction_day)
        AS unique_transaction_days,

    COUNT(DISTINCT week_number)
        AS unique_weeks,

    MIN(transaction_day) AS first_day,
    MAX(transaction_day) AS last_day,

    COUNT_IF(transaction_day <= 0)
        AS invalid_transaction_days,

    COUNT_IF(week_number <= 0)
        AS invalid_week_numbers

FROM transactions;

-- Identify transaction days assigned to multiple weeks

SELECT
    transaction_day,
    COUNT(DISTINCT week_number) AS assigned_weeks

FROM transactions

GROUP BY transaction_day

HAVING COUNT(DISTINCT week_number) > 1

ORDER BY transaction_day;

-- Validate campaign duration and observation coverage

WITH transaction_window AS (
    SELECT
        MIN(transaction_day) AS first_day,
        MAX(transaction_day) AS last_day
    FROM transactions
)

SELECT
    COUNT(*) AS total_campaigns,

    COUNT_IF(c.start_day > c.end_day)
        AS invalid_campaign_dates,

    COUNT_IF(c.start_day < t.first_day)
        AS campaigns_before_observation,

    COUNT_IF(c.end_day > t.last_day)
        AS campaigns_after_observation,

    MIN(c.end_day - c.start_day + 1)
        AS shortest_campaign_days,

    MAX(c.end_day - c.start_day + 1)
        AS longest_campaign_days

FROM campaigns c
CROSS JOIN transaction_window t;

-- Validate coupon redemptions against campaign periods

SELECT
    COUNT(*) AS total_redemptions,

    COUNT_IF(r.redemption_day < c.start_day)
        AS early_redemptions,

    COUNT_IF(r.redemption_day > c.end_day)
        AS late_redemptions,

    COUNT_IF(
        r.redemption_day BETWEEN c.start_day AND c.end_day
    ) AS valid_redemptions

FROM coupon_redemptions r

INNER JOIN campaigns c
    ON r.campaign_id = c.campaign_id;

-- 6. Investigate anomalies and outliers
-- Review product context before excluding zero-value lines or large quantities.
-- Fuel quantities and ordinary product units may use different scales.

-- Identify product categories associated with
-- zero-quantity and zero-sales transactions

SELECT
    COALESCE(NULLIF(TRIM(p.department), ''),
        'Unclassified') AS department,

    COALESCE(NULLIF(TRIM(p.category), ''),
        'Unclassified') AS category,

    COUNT(*) AS transaction_lines,
    COUNT(DISTINCT t.product_id) AS unique_products,
    SUM(t.retail_discount) AS retail_discount,
    SUM(t.coupon_discount) AS coupon_discount,
    SUM(t.coupon_match_discount) AS coupon_match_discount

FROM transactions t
LEFT JOIN products p
    ON t.product_id = p.product_id

WHERE t.quantity = 0
    AND t.sales_value = 0

GROUP BY 1, 2
ORDER BY transaction_lines DESC;

-- Investigate sales recorded without product quantities

SELECT
    t.product_id,
    p.department,
    p.category,
    p.subcategory,
    p.product_size,

    COUNT(*) AS transaction_lines,
    SUM(t.sales_value) AS total_sales,
    SUM(t.retail_discount) AS retail_discount,
    SUM(t.coupon_discount) AS coupon_discount

FROM transactions t
LEFT JOIN products p
    ON t.product_id = p.product_id

WHERE t.quantity = 0
    AND t.sales_value > 0

GROUP BY 1, 2, 3, 4, 5
ORDER BY total_sales DESC;

-- Identify potential fully discounted or zero-value items

SELECT
    p.department,
    p.category,

    COUNT(*) AS transaction_lines,
    COUNT(DISTINCT t.product_id) AS unique_products,
    SUM(t.quantity) AS total_quantity,
    SUM(t.retail_discount) AS retail_discount,
    SUM(t.coupon_discount) AS coupon_discount,
    SUM(t.coupon_match_discount) AS coupon_match_discount

FROM transactions t
LEFT JOIN products p
    ON t.product_id = p.product_id

WHERE t.quantity > 0
    AND t.sales_value = 0

GROUP BY p.department, p.category
ORDER BY transaction_lines DESC;

-- Evaluate transaction distributions using percentiles

SELECT
    'Quantity' AS metric,
    MIN(quantity) AS minimum_value,
    ROUND(AVG(quantity), 2) AS mean_value,
    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY quantity) AS median_value,
    PERCENTILE_CONT(0.95)
        WITHIN GROUP (ORDER BY quantity) AS p95,
    PERCENTILE_CONT(0.99)
        WITHIN GROUP (ORDER BY quantity) AS p99,
    MAX(quantity) AS maximum_value

FROM transactions

UNION ALL

SELECT
    'Sales Value',
    MIN(sales_value),
    ROUND(AVG(sales_value), 2),
    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY sales_value),
    PERCENTILE_CONT(0.95)
        WITHIN GROUP (ORDER BY sales_value),
    PERCENTILE_CONT(0.99)
        WITHIN GROUP (ORDER BY sales_value),
    MAX(sales_value)

FROM transactions;

-- Inspect highest recorded transaction quantities

SELECT
    t.product_id,
    t.basket_id,
    p.department,
    p.category,
    p.subcategory,
    p.product_size,
    t.quantity,
    t.sales_value,
    t.retail_discount

FROM transactions t
LEFT JOIN products p
    ON t.product_id = p.product_id

ORDER BY t.quantity DESC
LIMIT 30;

-- Inspect highest recorded transaction line sales

SELECT
    t.product_id,
    t.basket_id,
    p.department,
    p.category,
    p.subcategory,
    p.product_size,
    t.quantity,
    t.sales_value,
    t.retail_discount

FROM transactions t
LEFT JOIN products p
    ON t.product_id = p.product_id

ORDER BY t.sales_value DESC
LIMIT 20;

-- Investigate unexpected positive retail discount values

SELECT
    t.basket_id,
    t.product_id,
    p.department,
    p.category,
    p.subcategory,
    t.quantity,
    t.sales_value,
    t.retail_discount,
    t.coupon_discount,
    t.coupon_match_discount

FROM transactions t
LEFT JOIN products p
    ON t.product_id = p.product_id

WHERE t.retail_discount > 0

ORDER BY t.retail_discount DESC;

-- Identify campaigns extending beyond available data

WITH observation_period AS (
    SELECT
        MIN(transaction_day) AS first_day,
        MAX(transaction_day) AS last_day
    FROM transactions
)

SELECT
    c.campaign_id,
    c.campaign_type,
    c.start_day,
    c.end_day,
    o.last_day AS observation_end_day,

    c.end_day - c.start_day + 1
        AS campaign_duration,

    c.end_day - o.last_day
        AS unobserved_days

FROM campaigns c
CROSS JOIN observation_period o

WHERE c.end_day > o.last_day;

-- 7. Decisions for 04_data_cleaning_transformation.sql
-- The eight raw tables contain 39,609,514 rows in total. The sales baseline
-- covers 276,484 baskets and 2,500 purchasing households.
--
-- - Remove 5,164 excess coupon mapping rows across 1,824 repeated keys.
-- - Aggregate 15,245 additional promotion variants before joining to sales.
--   These are different promotion combinations, not exact duplicates.
-- - Preserve financial records. The 14,428 zero-quantity, zero-sales lines
--   carried -$10,328.53 in coupon discounts, including the amount in section 2.
-- - Flag 38 zero-quantity lines with positive sales, 4,451 positive-quantity
--   lines with zero sales and 10 lines with positive retail discounts.
-- - Review fuel quantities separately before comparing item counts.
-- - Campaign 24 ends on day 719, eight days beyond the available history.
--   Exclude it from comparisons that require the complete campaign window.
--
-- Apply cleaning rules in views and reconcile the result with the baseline.
-- The data supports sales analysis. Profitability requires additional cost data.
