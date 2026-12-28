-- Sales & Customer Analytics
-- 10. Power BI reporting views | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Run after 04. This script replaces seven persistent reporting views.
-- Run the reconciliation queries at the end before refreshing Power BI.
-- Findings in comments refer to the original saved run.

-- Create persistent reporting views to support dimensional modelling, interactive dashboards
-- and DAX calculations.
--
-- Reporting Scope
--
-- - Reporting weeks 50–101
-- - Transaction-level sales
-- - Household purchasing behaviour
-- - Product performance
-- - Campaign participation and redemption
--
-- All reporting views are reconciled against validated analytical datasets before Power BI
-- integration.

-- Configure reporting environment

USE CATALOG workspace;

USE SCHEMA retail_analytics;

-- Create transaction-level sales reporting view

CREATE OR REPLACE VIEW pbi_fact_sales AS

SELECT
    household_id,
    basket_id,
    product_id,
    store_id,
    transaction_day,
    transaction_hour,

    quantity,
    sales_value,
    retail_discount,
    coupon_discount,
    coupon_match_discount,

    positive_purchase_flag,
    retail_discount_flag,
    coupon_discount_flag,
    grocery_purchase_flag,
    fuel_flag,
    gift_card_flag,

    promotion_type,
    promotion_matched_flag,

    CASE
        WHEN transaction_hour BETWEEN 0 AND 5
            THEN 'Overnight'
        WHEN transaction_hour BETWEEN 6 AND 11
            THEN 'Morning'
        WHEN transaction_hour BETWEEN 12 AND 15
            THEN 'Afternoon'
        WHEN transaction_hour BETWEEN 16 AND 19
            THEN 'Evening'
        ELSE 'Night'
    END AS shopping_period

FROM vw_sales_enriched

WHERE week_number BETWEEN 50 AND 101;

-- Create product dimension reporting view

CREATE OR REPLACE VIEW pbi_dim_product AS

SELECT
    product_id,
    manufacturer_id,
    department,
    category,
    subcategory,
    brand,
    product_size

FROM vw_products_clean;

-- Create reporting-day dimension

CREATE OR REPLACE VIEW pbi_dim_date AS

WITH reporting_days AS (

    SELECT DISTINCT
        transaction_day,
        week_number

    FROM transactions

    WHERE week_number BETWEEN 50 AND 101
)

SELECT
    transaction_day,
    week_number,

    week_number - 49 AS reporting_week,

    DENSE_RANK() OVER (
        PARTITION BY week_number
        ORDER BY transaction_day
    ) AS relative_day,

    CASE
        WHEN week_number BETWEEN 50 AND 75
            THEN 'Previous Period'
        ELSE 'Current Period'
    END AS reporting_period,

    CASE
        WHEN week_number BETWEEN 50 AND 75
            THEN 1
        ELSE 2
    END AS period_sort,

    CASE
        WHEN week_number BETWEEN 50 AND 75
            THEN week_number - 49
        ELSE week_number - 75
    END AS week_within_period

FROM reporting_days;

-- Validate sales and dimension reporting views

SELECT
    'Sales Transaction Lines' AS validation_check,
    COUNT(*) AS actual_value,
    1474048 AS expected_value

FROM pbi_fact_sales

UNION ALL

SELECT
    'Total Sales',
    SUM(sales_value),
    4632938.00

FROM pbi_fact_sales

UNION ALL

SELECT
    'Unique Baskets',
    COUNT(DISTINCT basket_id),
    154998

FROM pbi_fact_sales

UNION ALL

SELECT
    'Unique Households',
    COUNT(DISTINCT household_id),
    2477

FROM pbi_fact_sales

UNION ALL

SELECT
    'Product Dimension Records',
    COUNT(*),
    92353

FROM pbi_dim_product

UNION ALL

SELECT
    'Duplicate Product Keys',
    COUNT(*) - COUNT(DISTINCT product_id),
    0

FROM pbi_dim_product

UNION ALL

SELECT
    'Reporting Days',
    COUNT(*),
    364

FROM pbi_dim_date

UNION ALL

SELECT
    'Unique Reporting Days',
    COUNT(DISTINCT transaction_day),
    364

FROM pbi_dim_date

UNION ALL

SELECT
    'Reporting Weeks',
    COUNT(DISTINCT reporting_week),
    52

FROM pbi_dim_date;

-- Create household-level performance reporting view

CREATE OR REPLACE VIEW pbi_fact_customer_performance AS

WITH household_metrics AS (

    SELECT
        household_id,

        SUM(CASE
            WHEN week_number BETWEEN 50 AND 75
            THEN sales_value ELSE 0
        END) AS previous_sales,

        SUM(CASE
            WHEN week_number BETWEEN 76 AND 101
            THEN sales_value ELSE 0
        END) AS current_sales,

        COUNT(DISTINCT CASE
            WHEN week_number BETWEEN 50 AND 75
            THEN basket_id
        END) AS previous_frequency,

        COUNT(DISTINCT CASE
            WHEN week_number BETWEEN 76 AND 101
            THEN basket_id
        END) AS current_frequency,

        COUNT(DISTINCT CASE
            WHEN week_number BETWEEN 50 AND 75
            THEN transaction_day
        END) AS previous_purchase_days,

        COUNT(DISTINCT CASE
            WHEN week_number BETWEEN 76 AND 101
            THEN transaction_day
        END) AS current_purchase_days,

        COUNT(DISTINCT basket_id) AS frequency,

        SUM(sales_value) AS monetary_value,

        705 - MAX(transaction_day) AS recency_days,

        COUNT(DISTINCT week_number) AS active_weeks

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101
        AND positive_purchase_flag = 1
        AND household_id IS NOT NULL

    GROUP BY household_id
),

previous_ranking AS (

    SELECT
        household_id,

        PERCENT_RANK() OVER (
            ORDER BY previous_sales DESC
        ) AS previous_rank

    FROM household_metrics

    WHERE previous_frequency > 0
),

customer_metrics AS (

    SELECT
        h.*,

        h.current_sales - h.previous_sales
            AS sales_change,

        h.current_frequency - h.previous_frequency
            AS frequency_change,

        h.current_purchase_days - h.previous_purchase_days
            AS purchase_days_change,

        CASE
            WHEN h.previous_frequency = 0
                THEN 'Current Period Only'
            WHEN h.current_frequency = 0
                THEN 'Previous Period Only'
            ELSE 'Retained'
        END AS participation_status,

        CASE
            WHEN r.previous_rank < 0.20
                THEN 'High Value'
            WHEN r.previous_rank < 0.50
                THEN 'Medium Value'
            WHEN r.previous_rank IS NOT NULL
                THEN 'Low Value'
            ELSE 'No Previous Purchases'
        END AS previous_value_segment

    FROM household_metrics h

    LEFT JOIN previous_ranking r
        ON h.household_id = r.household_id
)

SELECT
    *,

    CASE
        WHEN previous_value_segment <> 'High Value'
            THEN 'Not Applicable'

        WHEN current_frequency = 0
            THEN 'P1 - No Current Purchases'

        WHEN current_sales <= previous_sales * 0.50
         AND current_frequency < previous_frequency
            THEN 'P2 - Severe Deterioration'

        WHEN current_sales <= previous_sales * 0.75
         AND current_frequency < previous_frequency
            THEN 'P3 - Moderate Deterioration'

        WHEN current_frequency <= previous_frequency * 0.70
            THEN 'P4 - Frequency Watch'

        ELSE 'Monitor'
    END AS reengagement_priority

FROM customer_metrics;

-- Create household dimension with RFM segmentation

CREATE OR REPLACE VIEW pbi_dim_household AS

WITH household_profile AS (

    SELECT DISTINCT
        household_id,
        age_group,
        income_group,
        marital_status,
        homeownership_status,
        household_composition,
        household_size,
        children_category,
        demographic_available_flag

    FROM vw_sales_enriched

    WHERE household_id IS NOT NULL
),

rfm_ranking AS (

    SELECT
        household_id,
        recency_days,

        PERCENT_RANK() OVER (
            ORDER BY recency_days ASC
        ) AS recency_rank,

        PERCENT_RANK() OVER (
            ORDER BY frequency DESC
        ) AS frequency_rank,

        PERCENT_RANK() OVER (
            ORDER BY monetary_value DESC
        ) AS monetary_rank

    FROM pbi_fact_customer_performance
),

rfm_scoring AS (

    SELECT
        household_id,
        recency_days,

        CASE
            WHEN recency_rank < 0.20 THEN 5
            WHEN recency_rank < 0.40 THEN 4
            WHEN recency_rank < 0.60 THEN 3
            WHEN recency_rank < 0.80 THEN 2
            ELSE 1
        END AS r_score,

        CASE
            WHEN frequency_rank < 0.20 THEN 5
            WHEN frequency_rank < 0.40 THEN 4
            WHEN frequency_rank < 0.60 THEN 3
            WHEN frequency_rank < 0.80 THEN 2
            ELSE 1
        END AS f_score,

        CASE
            WHEN monetary_rank < 0.20 THEN 5
            WHEN monetary_rank < 0.40 THEN 4
            WHEN monetary_rank < 0.60 THEN 3
            WHEN monetary_rank < 0.80 THEN 2
            ELSE 1
        END AS m_score

    FROM rfm_ranking
)

SELECT
    h.*,

    r.r_score,
    r.f_score,
    r.m_score,

    CONCAT(
        CAST(r.r_score AS STRING),
        CAST(r.f_score AS STRING),
        CAST(r.m_score AS STRING)
    ) AS rfm_code,

    CASE
        WHEN r.household_id IS NULL
            THEN 'Outside Reporting Population'

        WHEN r.r_score >= 4
         AND r.f_score >= 4
         AND r.m_score >= 4
            THEN 'Champions'

        WHEN r.m_score >= 4
            THEN 'High-Value Customers'

        WHEN r.f_score >= 4
         AND r.m_score <= 2
            THEN 'Frequent Low-Spending Customers'

        WHEN r.f_score >= 3
            THEN 'Regular Customers'

        WHEN r.r_score >= 4
         AND r.f_score <= 2
            THEN 'Recent Occasional Customers'

        ELSE 'Occasional Customers'
    END AS customer_segment,

    CASE
        WHEN r.household_id IS NULL
            THEN 'Outside Reporting Population'

        WHEN r.recency_days <= 7
            THEN 'Recently Active'

        WHEN r.recency_days <= 28
            THEN 'Moderately Active'

        WHEN r.recency_days <= 56
            THEN 'Inactivity Watch'

        WHEN r.recency_days <= 90
            THEN 'Inactive'

        ELSE 'Extended Inactivity'
    END AS activity_status

FROM household_profile h

LEFT JOIN rfm_scoring r
    ON h.household_id = r.household_id;

-- Create campaign dimension for eligible reporting campaigns

CREATE OR REPLACE VIEW pbi_dim_campaign AS

SELECT
    campaign_id,

    CONCAT(
        'Campaign ',
        CAST(campaign_id AS STRING)
    ) AS campaign_name,

    campaign_type,
    start_day,
    end_day,
    campaign_duration

FROM vw_campaigns_clean

WHERE campaign_eligible_flag = 1
    AND start_day >= 342
    AND end_day <= 705;

-- Create household-campaign performance reporting view

CREATE OR REPLACE VIEW pbi_fact_campaign AS

WITH redemption_summary AS (

    SELECT
        r.household_id,
        r.campaign_id,

        COUNT(*) AS redemption_count,

        COUNT(DISTINCT r.coupon_upc)
            AS distinct_coupons_redeemed,

        MIN(r.redemption_day)
            AS first_redemption_day

    FROM coupon_redemptions r

    INNER JOIN pbi_dim_campaign c
        ON r.campaign_id = c.campaign_id
        AND r.redemption_day BETWEEN
            c.start_day AND c.end_day

    GROUP BY
        r.household_id,
        r.campaign_id
),

daily_purchases AS (

    SELECT
        household_id,
        transaction_day,

        SUM(sales_value) AS daily_sales,

        COUNT(DISTINCT basket_id)
            AS daily_baskets

    FROM vw_sales_enriched

    WHERE positive_purchase_flag = 1
        AND transaction_day <= 705

    GROUP BY
        household_id,
        transaction_day
),

campaign_spending AS (

    SELECT
        a.household_id,
        c.campaign_id,
        c.start_day,

        SUM(CASE
            WHEN t.transaction_day < c.start_day
            THEN t.daily_sales ELSE 0
        END) AS before_sales,

        SUM(CASE
            WHEN t.transaction_day >= c.start_day
            THEN t.daily_sales ELSE 0
        END) AS during_sales,

        SUM(CASE
            WHEN t.transaction_day < c.start_day
            THEN t.daily_baskets ELSE 0
        END) AS before_baskets,

        SUM(CASE
            WHEN t.transaction_day >= c.start_day
            THEN t.daily_baskets ELSE 0
        END) AS during_baskets

    FROM campaign_assignments a

    INNER JOIN pbi_dim_campaign c
        ON a.campaign_id = c.campaign_id

    LEFT JOIN daily_purchases t
        ON a.household_id = t.household_id
        AND t.transaction_day BETWEEN
            c.start_day - c.campaign_duration
            AND c.end_day

    WHERE c.start_day - c.campaign_duration >= 1

    GROUP BY
        a.household_id,
        c.campaign_id,
        c.start_day
)

SELECT
    s.household_id,
    s.campaign_id,

    COALESCE(r.redemption_count, 0)
        AS redemption_count,

    COALESCE(r.distinct_coupons_redeemed, 0)
        AS distinct_coupons_redeemed,

    r.first_redemption_day,

    r.first_redemption_day - s.start_day
        AS days_to_first_redemption,

    CASE
        WHEN r.household_id IS NOT NULL THEN 1
        ELSE 0
    END AS redemption_flag,

    CASE
        WHEN r.household_id IS NOT NULL
            THEN 'Redeemed'
        ELSE 'Not Redeemed'
    END AS redemption_status,

    s.before_sales,
    s.during_sales,
    s.before_baskets,
    s.during_baskets,

    s.during_sales - s.before_sales
        AS sales_change,

    s.during_baskets - s.before_baskets
        AS basket_change

FROM campaign_spending s

LEFT JOIN redemption_summary r
    ON s.household_id = r.household_id
    AND s.campaign_id = r.campaign_id;

-- Reconcile customer and campaign reporting views

WITH validation AS (

    SELECT
        'Household Dimension' AS validation_check,
        COUNT(*) AS actual_value,
        2500 AS expected_value
    FROM pbi_dim_household

    UNION ALL

    SELECT
        'Duplicate Household Keys',
        COUNT(*) - COUNT(DISTINCT household_id),
        0
    FROM pbi_dim_household

    UNION ALL

    SELECT
        'Customer Performance Records',
        COUNT(*),
        2477
    FROM pbi_fact_customer_performance

    UNION ALL

    SELECT
        'Eligible Customer Sales',
        SUM(monetary_value),
        4632925.21
    FROM pbi_fact_customer_performance

    UNION ALL

    SELECT
        'Eligible Customer Baskets',
        SUM(frequency),
        154523
    FROM pbi_fact_customer_performance

    UNION ALL

    SELECT
        'Retained Households',
        COUNT_IF(participation_status = 'Retained'),
        2354
    FROM pbi_fact_customer_performance

    UNION ALL

    SELECT
        'Champions',
        COUNT_IF(customer_segment = 'Champions'),
        577
    FROM pbi_dim_household

    UNION ALL

    SELECT
        'Previous High Value Households',
        COUNT_IF(previous_value_segment = 'High Value'),
        482
    FROM pbi_fact_customer_performance

    UNION ALL

    SELECT
        'Eligible Campaigns',
        COUNT(*),
        23
    FROM pbi_dim_campaign

    UNION ALL

    SELECT
        'Campaign Assignments',
        COUNT(*),
        6251
    FROM pbi_fact_campaign

    UNION ALL

    SELECT
        'Unique Campaign Assignments',
        COUNT(DISTINCT household_id, campaign_id),
        6251
    FROM pbi_fact_campaign

    UNION ALL

    SELECT
        'Redeemed Assignments',
        SUM(redemption_flag),
        798
    FROM pbi_fact_campaign

    UNION ALL

    SELECT
        'Total Coupon Redemptions',
        SUM(redemption_count),
        2143
    FROM pbi_fact_campaign
)

SELECT
    validation_check,
    expected_value,
    actual_value,

    actual_value - expected_value AS difference,

    CASE
        WHEN actual_value = expected_value
            THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM validation

ORDER BY validation_status, validation_check;

-- Validate referential integrity across reporting views

WITH relationship_checks AS (

    SELECT
        'Sales to Product' AS relationship_name,
        COUNT(*) AS unmatched_records

    FROM pbi_fact_sales f

    LEFT ANTI JOIN pbi_dim_product d
        ON f.product_id = d.product_id

    UNION ALL

    SELECT
        'Sales to Household',
        COUNT(*)

    FROM pbi_fact_sales f

    LEFT ANTI JOIN pbi_dim_household d
        ON f.household_id = d.household_id

    UNION ALL

    SELECT
        'Sales to Date',
        COUNT(*)

    FROM pbi_fact_sales f

    LEFT ANTI JOIN pbi_dim_date d
        ON f.transaction_day = d.transaction_day

    UNION ALL

    SELECT
        'Campaign to Household',
        COUNT(*)

    FROM pbi_fact_campaign f

    LEFT ANTI JOIN pbi_dim_household d
        ON f.household_id = d.household_id

    UNION ALL

    SELECT
        'Campaign to Campaign Dimension',
        COUNT(*)

    FROM pbi_fact_campaign f

    LEFT ANTI JOIN pbi_dim_campaign d
        ON f.campaign_id = d.campaign_id

    UNION ALL

    SELECT
        'Customer Performance to Household',
        COUNT(*)

    FROM pbi_fact_customer_performance f

    LEFT ANTI JOIN pbi_dim_household d
        ON f.household_id = d.household_id
)

SELECT
    relationship_name,
    unmatched_records,

    CASE
        WHEN unmatched_records = 0 THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM relationship_checks;

-- Verify reporting views available for Power BI

SHOW VIEWS IN workspace.retail_analytics
LIKE 'pbi_*';
