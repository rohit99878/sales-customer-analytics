-- Sales & Customer Analytics
-- 06. Customer segmentation and retention | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Run after 04 in a single SQL session. Use positive purchases for household metrics.
-- Findings in comments refer to the original saved run.

-- Business Background
--
-- Sales performance analysis identified a 2.56% increase in recorded sales despite a 3.69%
-- decline in household purchase frequency.
--
-- This analysis investigates changes in customer purchasing behaviour, spending
-- concentration and retention patterns.
--
-- Business Objectives
--
-- - Evaluate household purchasing frequency.
-- - Identify high-value customer segments.
-- - Measure customer-level sales concentration.
-- - Identify previously valuable households with declining purchasing activity.
-- - Evaluate repeat purchase behaviour.
-- - Investigate demographic differences in purchasing.
-- - Identify potential customer re-engagement opportunities.
--
-- Analytical Methods
--
-- - Customer-level aggregation
-- - RFM segmentation
-- - Pareto analysis
-- - Period-over-period customer comparison
-- - Customer retention analysis
-- - Behavioural segmentation
--
-- Analytical Scope
--
-- - Reporting period — Weeks 50–101
-- - Previous period — Weeks 50–75
-- - Current period — Weeks 76–101
-- - Customer identifier — Household ID
-- - Eligible purchases — Positive quantity and sales value
--
-- Source
--
-- workspace.retail_analytics.vw_sales_enriched

-- Configure analytical environment

USE CATALOG workspace;

USE SCHEMA retail_analytics;

-- 1. Customer Analysis Population Validation
--
-- Objective
--
-- Establish the eligible household population and transaction scope for customer behaviour
-- analysis.
--
-- Eligibility Criteria
--
-- - Transactions within reporting weeks 50–101.
-- - Positive transaction quantity.
-- - Positive sales value.
-- - Valid household identifier.
--
-- Validation Metrics
--
-- - Total and eligible transaction lines
-- - Total and eligible shopping baskets
-- - Total and eligible households
-- - Recorded and eligible sales
-- - Reporting period boundaries

-- Validate customer analysis population

SELECT
    COUNT(*) AS total_transaction_lines,

    COUNT_IF(
        positive_purchase_flag = 1
        AND household_id IS NOT NULL
    ) AS eligible_transaction_lines,

    COUNT(DISTINCT basket_id)
        AS total_baskets,

    COUNT(DISTINCT CASE
        WHEN positive_purchase_flag = 1
        AND household_id IS NOT NULL
        THEN basket_id
    END) AS eligible_baskets,

    COUNT(DISTINCT household_id)
        AS total_households,

    COUNT(DISTINCT CASE
        WHEN positive_purchase_flag = 1
        THEN household_id
    END) AS eligible_households,

    SUM(sales_value)
        AS recorded_sales,

    SUM(CASE
        WHEN positive_purchase_flag = 1
        AND household_id IS NOT NULL
        THEN sales_value
        ELSE 0
    END) AS eligible_sales,

    MIN(transaction_day)
        AS first_transaction_day,

    MAX(transaction_day)
        AS last_transaction_day

FROM vw_sales_enriched

WHERE week_number BETWEEN 50 AND 101;

-- Population Validation — Findings
--
-- Metric  |  Original  |  Eligible  |  Excluded
-- Transaction Lines  |  1,474,048  |  1,462,605  |  11,443
-- Shopping Baskets  |  154,998  |  154,523  |  475
-- Households  |  2,477  |  2,477  |  0
-- Recorded Sales  |  $4,632,938.00  |  $4,632,925.21  |  $12.79
--
-- Analytical Decision
--
-- - Retain all 2,477 eligible households.
-- - Use positive purchases for customer behaviour analysis.
-- - Exclude baskets without eligible purchases.
-- - Use transaction day 705 as the RFM reference date.
-- - Retain the original recorded sales population for financial reporting.
--
-- The eligibility criteria preserve the household population while removing transactions
-- that do not meet the purchase definition.

-- 2. Household Purchasing Behaviour and RFM Metrics
--
-- Business Objective
--
-- Evaluate household purchasing behaviour and identify differences in shopping frequency,
-- spending and recency.
--
-- Metric Definitions
--
-- Metric  |  Definition
-- Recency  |  Days since the last eligible purchase
-- Frequency  |  Number of distinct eligible baskets
-- Monetary Value  |  Total eligible sales
-- Average Basket Value  |  Eligible sales divided by eligible baskets
-- Active Weeks  |  Distinct weeks with eligible purchases
-- Purchase Days  |  Distinct days with eligible purchases
-- Product Diversity  |  Distinct products purchased
--
-- Analytical Grain
--
-- One record per household.

-- Create household-level purchasing behaviour metrics

CREATE OR REPLACE TEMP VIEW vw_household_rfm AS

SELECT
    household_id,

    MIN(transaction_day) AS first_purchase_day,

    MAX(transaction_day) AS last_purchase_day,

    705 - MAX(transaction_day) AS recency_days,

    COUNT(DISTINCT basket_id) AS frequency,

    SUM(sales_value) AS monetary_value,

    SUM(sales_value)
        / COUNT(DISTINCT basket_id)
        AS average_basket_value,

    COUNT(DISTINCT transaction_day)
        AS purchase_days,

    COUNT(DISTINCT week_number)
        AS active_weeks,

    COUNT(DISTINCT product_id)
        AS unique_products,

    COUNT(DISTINCT store_id)
        AS unique_stores,

    COUNT(*) AS transaction_lines

FROM vw_sales_enriched

WHERE week_number BETWEEN 50 AND 101
    AND positive_purchase_flag = 1
    AND household_id IS NOT NULL

GROUP BY household_id;

-- Validate household-level aggregation

SELECT
    COUNT(*) AS total_records,

    COUNT(DISTINCT household_id)
        AS unique_households,

    SUM(frequency) AS total_baskets,

    SUM(monetary_value) AS total_sales,

    SUM(transaction_lines) AS total_transaction_lines,

    MIN(recency_days) AS minimum_recency,

    MAX(recency_days) AS maximum_recency,

    CASE
        WHEN COUNT(*) = 2477
         AND COUNT(DISTINCT household_id) = 2477
         AND SUM(frequency) = 154523
         AND SUM(monetary_value) = 4632925.21
         AND SUM(transaction_lines) = 1462605
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_household_rfm;

-- Examine household purchasing behaviour distribution

SELECT
    COUNT(*) AS total_households,

    ROUND(AVG(recency_days), 2)
        AS average_recency,

    MEDIAN(recency_days)
        AS median_recency,

    ROUND(AVG(frequency), 2)
        AS average_frequency,

    MEDIAN(frequency)
        AS median_frequency,

    MIN(frequency)
        AS minimum_frequency,

    MAX(frequency)
        AS maximum_frequency,

    ROUND(AVG(monetary_value), 2)
        AS average_household_spending,

    ROUND(MEDIAN(monetary_value), 2)
        AS median_household_spending,

    MIN(monetary_value)
        AS minimum_household_spending,

    MAX(monetary_value)
        AS maximum_household_spending,

    ROUND(AVG(active_weeks), 2)
        AS average_active_weeks,

    ROUND(AVG(unique_products), 2)
        AS average_unique_products

FROM vw_household_rfm;

-- Evaluate RFM percentile distributions

SELECT
    PERCENTILE(
        recency_days,
        ARRAY(0.10, 0.20, 0.25, 0.50, 0.75, 0.80, 0.90, 0.95)
    ) AS recency_percentiles,

    PERCENTILE(
        frequency,
        ARRAY(0.10, 0.20, 0.25, 0.50, 0.75, 0.80, 0.90, 0.95)
    ) AS frequency_percentiles,

    PERCENTILE(
        monetary_value,
        ARRAY(0.10, 0.20, 0.25, 0.50, 0.75, 0.80, 0.90, 0.95)
    ) AS monetary_percentiles

FROM vw_household_rfm;

-- Household Purchasing Behaviour — Findings
--
-- Metric  |  Mean  |  Median  |  Maximum
-- Recency (Days)  |  21.79  |  6  |  334
-- Purchase Frequency  |  62.38  |  43  |  720
-- Monetary Value  |  $1,870.38  |  $1,214.10  |  $26,387.81
--
-- Distribution Characteristics
--
-- - Household spending and purchase frequency exhibit right-skewed distributions.
-- - Median household spending is substantially below average household spending.
-- - The median household made 43 purchases during the reporting period.
-- - The 90th percentile of recency is 57 days.
-- - Extreme purchasing frequency requires further investigation before customer
--   classification.
--
-- Validation
--
-- Household-level aggregation preserved all eligible transaction lines, shopping baskets and
-- sales.

-- 3. High-Frequency Household Investigation
--
-- Objective
--
-- Investigate households exhibiting unusually high purchase frequency and evaluate whether
-- their purchasing patterns warrant additional treatment.
--
-- Investigation Metrics
--
-- - Total shopping baskets
-- - Distinct purchase days
-- - Baskets per purchase day
-- - Active shopping weeks
-- - Average basket value
-- - Total household spending
-- - Distinct stores visited
-- - Product diversity

-- Investigate households with the highest purchase frequency

SELECT
    household_id,

    frequency,

    purchase_days,

    ROUND(
        frequency * 1.0 / purchase_days,
        2
    ) AS baskets_per_purchase_day,

    active_weeks,

    monetary_value,

    ROUND(average_basket_value, 2)
        AS average_basket_value,

    unique_products,

    unique_stores,

    recency_days

FROM vw_household_rfm

ORDER BY frequency DESC, household_id

LIMIT 15;

-- Investigate multiple shopping baskets on the same day

WITH daily_household_activity AS (

    SELECT
        household_id,
        transaction_day,

        COUNT(DISTINCT basket_id)
            AS daily_baskets,

        COUNT(DISTINCT store_id)
            AS daily_stores,

        SUM(sales_value)
            AS daily_sales

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101
        AND positive_purchase_flag = 1
        AND household_id IS NOT NULL

    GROUP BY
        household_id,
        transaction_day
)

SELECT
    household_id,

    COUNT(*) AS purchase_days,

    SUM(daily_baskets) AS total_baskets,

    MAX(daily_baskets) AS maximum_daily_baskets,

    COUNT_IF(daily_baskets > 1)
        AS multiple_basket_days,

    COUNT_IF(daily_baskets >= 5)
        AS five_or_more_basket_days,

    COUNT_IF(daily_stores > 1)
        AS multiple_store_days,

    ROUND(AVG(daily_baskets), 2)
        AS average_daily_baskets,

    SUM(daily_sales) AS total_sales

FROM daily_household_activity

GROUP BY household_id

ORDER BY total_baskets DESC, household_id

LIMIT 15;

-- Quantify high-frequency household concentration

WITH frequency_groups AS (

    SELECT
        household_id,
        frequency,
        monetary_value,

        CASE
            WHEN frequency >= 365 THEN '01 - 365+'
            WHEN frequency >= 200 THEN '02 - 200–364'
            WHEN frequency >= 100 THEN '03 - 100–199'
            WHEN frequency >= 50 THEN '04 - 50–99'
            WHEN frequency >= 20 THEN '05 - 20–49'
            WHEN frequency >= 10 THEN '06 - 10–19'
            ELSE '07 - 1–9'
        END AS frequency_band

    FROM vw_household_rfm
)

SELECT
    frequency_band,

    COUNT(*) AS total_households,

    SUM(frequency) AS total_baskets,

    SUM(monetary_value) AS total_sales,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (),
        2
    ) AS household_contribution_pct,

    ROUND(
        100.0 * SUM(frequency)
        / SUM(SUM(frequency)) OVER (),
        2
    ) AS basket_contribution_pct,

    ROUND(
        100.0 * SUM(monetary_value)
        / SUM(SUM(monetary_value)) OVER (),
        2
    ) AS sales_contribution_pct

FROM frequency_groups

GROUP BY frequency_band

ORDER BY frequency_band;

-- High-Frequency Household Investigation — Findings
--
-- - The highest-frequency household recorded 720 baskets across 301 purchase days and 51
--   active weeks.
-- - Fifteen households recorded at least 365 baskets.
-- - These households represented 0.61% of the eligible population and contributed 2.68% of
--   eligible sales.
-- - Households recording at least 100 baskets contributed approximately 44.24% of eligible
--   sales.
-- - High purchase frequency did not consistently correspond to high household spending.
--
-- Analytical Decision
--
-- Retain all eligible households for RFM segmentation.
--
-- High-frequency purchasing activity was distributed throughout the reporting period, with
-- no confirmed evidence of erroneous records.
--
-- Purchase frequency is measured using distinct baskets. Multiple baskets on a single day
-- may represent separate transactions within the same shopping visit.

-- 4. RFM Scoring
--
-- Business Objective
--
-- Classify households according to purchasing recency, frequency and monetary contribution
-- to support customer segmentation and retention analysis.
--
-- Scoring Methodology
--
-- Each RFM dimension receives a score between 1 and 5 using percentile-based ranking.
--
-- Dimension  |  Score 5  |  Score 1
-- Recency  |  Most recent purchases  |  Least recent purchases
-- Frequency  |  Highest purchase frequency  |  Lowest purchase frequency
-- Monetary  |  Highest spending  |  Lowest spending
--
-- Scoring Rules
--
-- - Use PERCENT_RANK to preserve identical scores for identical metric values.
-- - Assign higher recency scores to lower recency values.
-- - Assign higher frequency scores to higher basket counts.
-- - Assign higher monetary scores to higher spending.
-- - Allow unequal group sizes where tied values occur.
--
-- Expected Output
--
-- One record per household containing purchasing metrics, individual RFM scores and a
-- combined RFM code.

-- Calculate percentile-based household RFM scores

CREATE OR REPLACE TEMP VIEW vw_household_rfm_scored AS

WITH percentile_ranking AS (

    SELECT
        *,

        PERCENT_RANK() OVER (
            ORDER BY recency_days ASC
        ) AS recency_rank,

        PERCENT_RANK() OVER (
            ORDER BY frequency DESC
        ) AS frequency_rank,

        PERCENT_RANK() OVER (
            ORDER BY monetary_value DESC
        ) AS monetary_rank

    FROM vw_household_rfm
),

rfm_scoring AS (

    SELECT
        *,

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

    FROM percentile_ranking
)

SELECT
    *,

    CONCAT(
        CAST(r_score AS STRING),
        CAST(f_score AS STRING),
        CAST(m_score AS STRING)
    ) AS rfm_code

FROM rfm_scoring;

-- Validate RFM scoring and financial preservation

SELECT
    COUNT(*) AS total_households,

    COUNT(DISTINCT household_id)
        AS unique_households,

    COUNT(DISTINCT rfm_code)
        AS unique_rfm_combinations,

    COUNT_IF(
        r_score IS NULL
        OR f_score IS NULL
        OR m_score IS NULL
    ) AS missing_scores,

    COUNT_IF(
        r_score NOT BETWEEN 1 AND 5
        OR f_score NOT BETWEEN 1 AND 5
        OR m_score NOT BETWEEN 1 AND 5
    ) AS invalid_scores,

    SUM(frequency) AS total_baskets,

    SUM(monetary_value) AS total_sales,

    CASE
        WHEN COUNT(*) = 2477
         AND COUNT(DISTINCT household_id) = 2477
         AND SUM(frequency) = 154523
         AND SUM(monetary_value) = 4632925.21
         AND COUNT_IF(
             r_score BETWEEN 1 AND 5
             AND f_score BETWEEN 1 AND 5
             AND m_score BETWEEN 1 AND 5
         ) = 2477
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_household_rfm_scored;

-- Evaluate score distribution and metric boundaries

SELECT
    'Recency' AS metric,
    r_score AS score,
    COUNT(*) AS households,
    MIN(recency_days) AS minimum_value,
    MAX(recency_days) AS maximum_value,
    ROUND(AVG(recency_days), 2) AS average_value

FROM vw_household_rfm_scored

GROUP BY r_score

UNION ALL

SELECT
    'Frequency',
    f_score,
    COUNT(*),
    MIN(frequency),
    MAX(frequency),
    ROUND(AVG(frequency), 2)

FROM vw_household_rfm_scored

GROUP BY f_score

UNION ALL

SELECT
    'Monetary',
    m_score,
    COUNT(*),
    MIN(monetary_value),
    MAX(monetary_value),
    ROUND(AVG(monetary_value), 2)

FROM vw_household_rfm_scored

GROUP BY m_score

ORDER BY metric, score DESC;

-- Identify the highest-contributing RFM combinations

SELECT
    rfm_code,

    COUNT(*) AS total_households,

    ROUND(AVG(recency_days), 2)
        AS average_recency,

    ROUND(AVG(frequency), 2)
        AS average_frequency,

    ROUND(AVG(monetary_value), 2)
        AS average_household_spending,

    SUM(monetary_value) AS total_sales,

    ROUND(
        100.0 * SUM(monetary_value)
        / SUM(SUM(monetary_value)) OVER (),
        2
    ) AS sales_contribution_pct

FROM vw_household_rfm_scored

GROUP BY rfm_code

ORDER BY total_sales DESC

LIMIT 20;

-- RFM Scoring — Findings
--
-- - All 2,477 households received valid RFM scores.
-- - 100 distinct RFM combinations were observed.
-- - No missing or invalid scores were identified.
-- - Identical metric values received identical scores.
-- - Household-level financial totals were preserved.
--
-- Customer Value Concentration
--
-- The highest-performing RFM combination, 555, contained 196 households.
--
-- These households represented 7.91% of the eligible population and contributed 25.74% of
-- eligible sales.
--
-- Households scoring at least four across all three dimensions contributed 52.44% of
-- eligible sales while representing 23.29% of households.
--
-- Analytical Implication
--
-- The observed concentration indicates substantial dependence on a relatively small group of
-- recently active, frequent and high-spending households.

-- 5. Customer Behavioural Segmentation
--
-- Business Objective
--
-- Translate RFM scores into actionable household segments to support retention, engagement
-- and marketing analysis.
--
-- Segmentation Framework
--
-- Households are classified across two dimensions.
--
-- Behavioural Segment
--
-- - Champions
-- - High-Value Customers
-- - Frequent Low-Spending Customers
-- - Regular Customers
-- - Recent Occasional Customers
-- - Occasional Customers
--
-- Activity Status
--
-- Status  |  Recency
-- Recently Active  |  0–7 days
-- Moderately Active  |  8–28 days
-- Inactivity Watch  |  29–56 days
-- Inactive  |  57–90 days
-- Extended Inactivity  |  Above 90 days
--
-- Methodology
--
-- - Apply mutually exclusive behavioural classifications using ordered business rules.
-- - Evaluate inactivity independently using elapsed days.
-- - Preserve all eligible households.
-- - Treat inactivity thresholds as analytical business assumptions rather than confirmed
--   churn indicators.

-- Create customer behavioural segments and activity status

CREATE OR REPLACE TEMP VIEW vw_customer_segments AS

SELECT
    *,

    CASE
        WHEN r_score >= 4
         AND f_score >= 4
         AND m_score >= 4
            THEN 'Champions'

        WHEN m_score >= 4
            THEN 'High-Value Customers'

        WHEN f_score >= 4
         AND m_score <= 2
            THEN 'Frequent Low-Spending Customers'

        WHEN f_score >= 3
            THEN 'Regular Customers'

        WHEN r_score >= 4
         AND f_score <= 2
            THEN 'Recent Occasional Customers'

        ELSE 'Occasional Customers'
    END AS customer_segment,

    CASE
        WHEN recency_days <= 7
            THEN 'Recently Active'

        WHEN recency_days <= 28
            THEN 'Moderately Active'

        WHEN recency_days <= 56
            THEN 'Inactivity Watch'

        WHEN recency_days <= 90
            THEN 'Inactive'

        ELSE 'Extended Inactivity'
    END AS activity_status,

    CASE
        WHEN recency_days > 56 THEN 1
        ELSE 0
    END AS inactive_flag,

    CASE
        WHEN m_score >= 4 THEN 1
        ELSE 0
    END AS high_value_flag

FROM vw_household_rfm_scored;

-- Validate customer segmentation

SELECT
    COUNT(*) AS total_households,

    COUNT(DISTINCT household_id)
        AS unique_households,

    COUNT(DISTINCT customer_segment)
        AS total_segments,

    COUNT(DISTINCT activity_status)
        AS total_activity_statuses,

    COUNT_IF(customer_segment IS NULL)
        AS missing_segments,

    COUNT_IF(activity_status IS NULL)
        AS missing_activity_status,

    SUM(frequency) AS total_baskets,

    SUM(monetary_value) AS total_sales,

    CASE
        WHEN COUNT(*) = 2477
         AND COUNT(DISTINCT household_id) = 2477
         AND COUNT_IF(customer_segment IS NULL) = 0
         AND COUNT_IF(activity_status IS NULL) = 0
         AND SUM(frequency) = 154523
         AND SUM(monetary_value) = 4632925.21
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_customer_segments;

-- Evaluate customer segment performance

SELECT
    customer_segment,

    COUNT(*) AS total_households,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (),
        2
    ) AS household_contribution_pct,

    SUM(monetary_value) AS total_sales,

    ROUND(
        100.0 * SUM(monetary_value)
        / SUM(SUM(monetary_value)) OVER (),
        2
    ) AS sales_contribution_pct,

    ROUND(AVG(monetary_value), 2)
        AS average_household_spending,

    ROUND(AVG(frequency), 2)
        AS average_frequency,

    ROUND(AVG(recency_days), 2)
        AS average_recency,

    ROUND(
        SUM(monetary_value)
        / SUM(frequency),
        2
    ) AS average_basket_value,

    ROUND(AVG(active_weeks), 2)
        AS average_active_weeks,

    ROUND(AVG(unique_products), 2)
        AS average_unique_products

FROM vw_customer_segments

GROUP BY customer_segment

ORDER BY total_sales DESC;

-- Evaluate customer inactivity and historical spending

SELECT
    activity_status,

    COUNT(*) AS total_households,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (),
        2
    ) AS household_contribution_pct,

    SUM(monetary_value) AS historical_sales,

    ROUND(
        100.0 * SUM(monetary_value)
        / SUM(SUM(monetary_value)) OVER (),
        2
    ) AS historical_sales_contribution_pct,

    ROUND(AVG(monetary_value), 2)
        AS average_household_spending,

    ROUND(AVG(frequency), 2)
        AS average_frequency,

    SUM(high_value_flag)
        AS high_value_households,

    MIN(recency_days) AS minimum_recency,

    MAX(recency_days) AS maximum_recency

FROM vw_customer_segments

GROUP BY activity_status

ORDER BY minimum_recency;

-- Evaluate inactivity across behavioural segments

SELECT
    customer_segment,

    COUNT(*) AS total_households,

    COUNT_IF(recency_days <= 7)
        AS recently_active,

    COUNT_IF(recency_days BETWEEN 8 AND 28)
        AS moderately_active,

    COUNT_IF(recency_days BETWEEN 29 AND 56)
        AS inactivity_watch,

    COUNT_IF(recency_days BETWEEN 57 AND 90)
        AS inactive,

    COUNT_IF(recency_days > 90)
        AS extended_inactivity,

    SUM(inactive_flag)
        AS total_inactive_households,

    ROUND(
        100.0 * SUM(inactive_flag)
        / COUNT(*),
        2
    ) AS inactivity_rate_pct,

    SUM(
        CASE
            WHEN inactive_flag = 1
            THEN monetary_value
            ELSE 0
        END
    ) AS inactive_household_historical_sales

FROM vw_customer_segments

GROUP BY customer_segment

ORDER BY inactive_household_historical_sales DESC;

-- 6. Customer Value Deterioration Analysis
--
-- Compare household purchasing behaviour across two equal 26-week periods to identify
-- changes in spending, purchase frequency and customer participation.
--
-- - Previous period — Weeks 50–75
-- - Current period — Weeks 76–101
--
-- Customer value classification uses previous-period spending to prevent future information
-- leakage.

-- Compare household performance across reporting periods

CREATE OR REPLACE TEMP VIEW vw_household_period_comparison AS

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
        END) AS current_frequency

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101
        AND positive_purchase_flag = 1
        AND household_id IS NOT NULL

    GROUP BY household_id
),

previous_customer_ranking AS (

    SELECT
        household_id,

        PERCENT_RANK() OVER (
            ORDER BY previous_sales DESC
        ) AS previous_spending_rank

    FROM household_metrics

    WHERE previous_frequency > 0
)

SELECT
    h.*,

    h.current_sales - h.previous_sales
        AS sales_change,

    h.current_frequency - h.previous_frequency
        AS frequency_change,

    ROUND(
        100.0 * (h.current_sales - h.previous_sales)
        / NULLIF(h.previous_sales, 0),
        2
    ) AS sales_change_pct,

    ROUND(
        100.0 * (h.current_frequency - h.previous_frequency)
        / NULLIF(h.previous_frequency, 0),
        2
    ) AS frequency_change_pct,

    CASE
        WHEN h.previous_frequency = 0
            THEN 'Current Period Only'
        WHEN h.current_frequency = 0
            THEN 'Previous Period Only'
        ELSE 'Retained'
    END AS participation_status,

    CASE
        WHEN r.previous_spending_rank < 0.20
            THEN 'High Value'
        WHEN r.previous_spending_rank < 0.50
            THEN 'Medium Value'
        WHEN r.previous_spending_rank IS NOT NULL
            THEN 'Low Value'
        ELSE 'No Previous Purchases'
    END AS previous_value_segment

FROM household_metrics h

LEFT JOIN previous_customer_ranking r
    ON h.household_id = r.household_id;

-- Reconcile household period metrics

SELECT
    COUNT(*) AS total_households,

    COUNT(DISTINCT household_id) AS unique_households,

    COUNT_IF(previous_frequency > 0)
        AS previous_active_households,

    COUNT_IF(current_frequency > 0)
        AS current_active_households,

    SUM(previous_sales) AS previous_sales,

    SUM(current_sales) AS current_sales,

    SUM(sales_change) AS net_sales_change,

    SUM(previous_frequency) AS previous_baskets,

    SUM(current_frequency) AS current_baskets,

    SUM(frequency_change) AS net_basket_change,

    CASE
        WHEN COUNT(*) = 2477
         AND COUNT(DISTINCT household_id) = 2477
         AND SUM(previous_sales + current_sales) = 4632925.21
         AND SUM(previous_frequency + current_frequency) = 154523
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_household_period_comparison;

-- Evaluate household participation and sales movement

SELECT
    participation_status,

    COUNT(*) AS households,

    SUM(previous_sales) AS previous_sales,

    SUM(current_sales) AS current_sales,

    SUM(sales_change) AS net_sales_change,

    SUM(previous_frequency) AS previous_baskets,

    SUM(current_frequency) AS current_baskets,

    SUM(frequency_change) AS net_basket_change

FROM vw_household_period_comparison

GROUP BY participation_status

ORDER BY households DESC;

-- Evaluate deterioration across historical customer segments

SELECT
    previous_value_segment,

    COUNT(*) AS total_households,

    COUNT_IF(current_frequency = 0)
        AS households_without_current_purchases,

    COUNT_IF(current_frequency < previous_frequency)
        AS declining_frequency_households,

    COUNT_IF(current_sales < previous_sales)
        AS declining_spending_households,

    SUM(previous_sales) AS previous_sales,

    SUM(current_sales) AS current_sales,

    SUM(sales_change) AS net_sales_change,

    ROUND(
        100.0 * SUM(sales_change)
        / NULLIF(SUM(previous_sales), 0),
        2
    ) AS sales_growth_pct,

    SUM(frequency_change) AS net_basket_change,

    ROUND(
        100.0 * SUM(frequency_change)
        / NULLIF(SUM(previous_frequency), 0),
        2
    ) AS basket_growth_pct

FROM vw_household_period_comparison

GROUP BY previous_value_segment

ORDER BY previous_sales DESC;

-- Measure spending deterioration among previously high-value households

WITH deterioration AS (

    SELECT
        *,

        CASE
            WHEN current_frequency = 0
                THEN '01 - No Current Purchases'

            WHEN current_sales <= previous_sales * 0.50
                THEN '02 - Decline of 50% or More'

            WHEN current_sales <= previous_sales * 0.75
                THEN '03 - Decline of 25% to Below 50%'

            WHEN current_sales < previous_sales
                THEN '04 - Decline Below 25%'

            WHEN current_sales = previous_sales
                THEN '05 - Stable'

            ELSE '06 - Growth'
        END AS spending_movement

    FROM vw_household_period_comparison

    WHERE previous_value_segment = 'High Value'
)

SELECT
    spending_movement,

    COUNT(*) AS households,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (),
        2
    ) AS household_pct,

    SUM(previous_sales) AS previous_sales,

    SUM(current_sales) AS current_sales,

    SUM(sales_change) AS net_sales_change,

    SUM(frequency_change) AS net_basket_change

FROM deterioration

GROUP BY spending_movement

ORDER BY spending_movement;

-- Identify combined spending and frequency deterioration

WITH behaviour_change AS (

    SELECT
        *,

        CASE
            WHEN current_frequency = 0
                THEN 'No Current Purchases'

            WHEN current_sales < previous_sales
             AND current_frequency < previous_frequency
                THEN 'Spending and Frequency Declined'

            WHEN current_sales < previous_sales
                THEN 'Spending Declined Only'

            WHEN current_frequency < previous_frequency
                THEN 'Frequency Declined Only'

            ELSE 'Stable or Improved'
        END AS behaviour_status

    FROM vw_household_period_comparison

    WHERE previous_value_segment = 'High Value'
)

SELECT
    behaviour_status,

    COUNT(*) AS households,

    SUM(previous_sales) AS previous_sales,

    SUM(current_sales) AS current_sales,

    SUM(sales_change) AS net_sales_change,

    SUM(frequency_change) AS net_basket_change,

    ROUND(
        SUM(previous_sales)
        / NULLIF(SUM(previous_frequency), 0),
        2
    ) AS previous_basket_value,

    ROUND(
        SUM(current_sales)
        / NULLIF(SUM(current_frequency), 0),
        2
    ) AS current_basket_value

FROM behaviour_change

GROUP BY behaviour_status

ORDER BY net_sales_change;

-- Measure repeat purchases within 30, 60 and 90 days

WITH eligible_purchases AS (

    SELECT DISTINCT
        household_id,
        transaction_day

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101
        AND positive_purchase_flag = 1
        AND household_id IS NOT NULL
),

purchase_sequence AS (

    SELECT
        household_id,
        transaction_day,

        LEAD(transaction_day) OVER (
            PARTITION BY household_id
            ORDER BY transaction_day
        ) AS next_purchase_day,

        ROW_NUMBER() OVER (
            PARTITION BY household_id
            ORDER BY transaction_day
        ) AS purchase_sequence_number

    FROM eligible_purchases
),

eligible_cohort AS (

    SELECT
        household_id,

        next_purchase_day - transaction_day
            AS days_to_repeat

    FROM purchase_sequence

    WHERE purchase_sequence_number = 1
        AND transaction_day <= 705 - 90
)

SELECT
    COUNT(*) AS eligible_households,

    COUNT_IF(days_to_repeat <= 30)
        AS repeat_within_30_days,

    COUNT_IF(days_to_repeat <= 60)
        AS repeat_within_60_days,

    COUNT_IF(days_to_repeat <= 90)
        AS repeat_within_90_days,

    ROUND(
        100.0 * COUNT_IF(days_to_repeat <= 30)
        / COUNT(*), 2
    ) AS repeat_rate_30_days,

    ROUND(
        100.0 * COUNT_IF(days_to_repeat <= 60)
        / COUNT(*), 2
    ) AS repeat_rate_60_days,

    ROUND(
        100.0 * COUNT_IF(days_to_repeat <= 90)
        / COUNT(*), 2
    ) AS repeat_rate_90_days

FROM eligible_cohort;

-- Measure household sales concentration

WITH household_ranking AS (

    SELECT
        household_id,
        monetary_value,

        PERCENT_RANK() OVER (
            ORDER BY monetary_value DESC
        ) AS spending_rank

    FROM vw_household_rfm
),

customer_groups AS (

    SELECT
        *,

        CASE
            WHEN spending_rank < 0.20 THEN 'Top 20%'
            WHEN spending_rank < 0.50 THEN 'Next 30%'
            ELSE 'Bottom 50%'
        END AS spending_group

    FROM household_ranking
)

SELECT
    spending_group,

    COUNT(*) AS total_households,

    SUM(monetary_value) AS total_sales,

    ROUND(AVG(monetary_value), 2)
        AS average_household_spending,

    ROUND(
        100.0 * SUM(monetary_value)
        / SUM(SUM(monetary_value)) OVER (),
        2
    ) AS sales_contribution_pct

FROM customer_groups

GROUP BY spending_group

ORDER BY total_sales DESC;

-- Compare purchasing behaviour across demographic groups

WITH household_profile AS (

    SELECT DISTINCT
        household_id,
        age_group,
        income_group,
        demographic_available_flag

    FROM vw_sales_enriched
),

demographic_metrics AS (

    SELECT
        r.household_id,
        r.frequency,
        r.monetary_value,
        r.recency_days,
        d.age_group,
        d.income_group

    FROM vw_household_rfm r

    INNER JOIN household_profile d
        ON r.household_id = d.household_id

    WHERE d.demographic_available_flag = 1
)

SELECT
    'Age Group' AS demographic_type,
    age_group AS demographic_segment,

    COUNT(*) AS households,

    ROUND(AVG(monetary_value), 2)
        AS average_spending,

    ROUND(MEDIAN(monetary_value), 2)
        AS median_spending,

    ROUND(AVG(frequency), 2)
        AS average_frequency,

    ROUND(AVG(recency_days), 2)
        AS average_recency,

    ROUND(
        SUM(monetary_value) / SUM(frequency),
        2
    ) AS average_basket_value

FROM demographic_metrics

GROUP BY age_group

UNION ALL

SELECT
    'Income Group',
    income_group,
    COUNT(*),
    ROUND(AVG(monetary_value), 2),
    ROUND(MEDIAN(monetary_value), 2),
    ROUND(AVG(frequency), 2),
    ROUND(AVG(recency_days), 2),

    ROUND(
        SUM(monetary_value) / SUM(frequency),
        2
    )

FROM demographic_metrics

GROUP BY income_group

ORDER BY demographic_type, average_spending DESC;

-- Identify previously high-value households
-- experiencing substantial behavioural deterioration

CREATE OR REPLACE TEMP VIEW vw_reengagement_candidates AS

SELECT
    p.household_id,

    p.previous_sales,
    p.current_sales,
    p.sales_change,
    p.sales_change_pct,

    p.previous_frequency,
    p.current_frequency,
    p.frequency_change_pct,

    r.recency_days,

    CASE
        WHEN p.current_frequency = 0
            THEN 'P1 - No Current Purchases'

        WHEN p.current_sales <= p.previous_sales * 0.50
         AND p.current_frequency < p.previous_frequency
            THEN 'P2 - Severe Deterioration'

        WHEN p.current_sales <= p.previous_sales * 0.75
         AND p.current_frequency < p.previous_frequency
            THEN 'P3 - Moderate Deterioration'

        WHEN p.current_frequency <= p.previous_frequency * 0.70
            THEN 'P4 - Frequency Watch'

        ELSE 'Monitor'
    END AS reengagement_priority

FROM vw_household_period_comparison p

INNER JOIN vw_household_rfm r
    ON p.household_id = r.household_id

WHERE p.previous_value_segment = 'High Value';

-- Quantify re-engagement opportunities

SELECT
    reengagement_priority,

    COUNT(*) AS households,

    SUM(previous_sales) AS previous_sales,

    SUM(current_sales) AS current_sales,

    SUM(sales_change) AS net_sales_change,

    ROUND(AVG(recency_days), 2)
        AS average_recency,

    ROUND(
        100.0 * SUM(sales_change)
        / NULLIF(SUM(previous_sales), 0),
        2
    ) AS sales_change_pct,

    ROUND(
        100.0 * (
            SUM(current_frequency)
            - SUM(previous_frequency)
        ) / NULLIF(SUM(previous_frequency), 0),
        2
    ) AS frequency_change_pct

FROM vw_reengagement_candidates

GROUP BY reengagement_priority

ORDER BY reengagement_priority;

-- 7. Key Findings and Business Recommendations
--
-- Customer Value Concentration
--
-- - The top 20% of households contributed 54.47% of eligible sales.
-- - Champions represented 23.29% of households and contributed 52.44% of eligible sales.
--
-- Customer Retention
--
-- - Observed period-over-period household retention was 97.80%.
-- - Retained households recorded 2,672 fewer baskets.
-- - The 90-day repeat purchase rate reached 95.68% among households with complete
--   observation windows.
--
-- Customer Value Deterioration
--
-- - Previously high-value households recorded an 8.15% spending decline and a 12.52% basket
--   decline.
-- - 123 households experienced simultaneous spending declines of at least 25% and declining
--   purchase frequency.
-- - Their combined recorded sales declined by $149,701.97.
--
-- Recommendations
--
-- - Prioritise investigation of previously high-value households experiencing substantial
--   deterioration.
-- - Test targeted engagement campaigns using control groups.
-- - Monitor purchase frequency alongside household spending.
-- - Evaluate customer value migration across reporting periods.
--
-- Limitations
--
-- - Demographic information covers 801 households.
-- - Observed inactivity does not establish permanent churn.
-- - Repeat purchases are measured from the first observed purchase within the reporting
--   window.
-- - Historical spending changes may reflect seasonality, regression to the mean and changing
--   purchase patterns.
