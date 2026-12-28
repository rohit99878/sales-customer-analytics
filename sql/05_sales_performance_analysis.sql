-- Sales & Customer Analytics
-- 05. Sales performance analysis | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Run after 04. Keep the same SQL session for all temporary views in this script.
-- Findings in comments refer to the original saved run.

-- Business Objective
--
-- Evaluate historical sales performance, identify the underlying drivers of sales growth and
-- determine opportunities for commercial improvement.
--
-- Key Stakeholders
--
-- - Retail Director
-- - Sales Manager
-- - Category Manager
-- - Senior Management
--
-- Business Questions
--
-- ID  |  Business Question
-- SQ01  |  How have weekly sales changed over time?
-- SQ02  |  Is sales growth driven by household participation, purchase frequency or basket value?
-- SQ03  |  Which departments and categories contribute most to sales?
-- SQ04  |  Which categories are experiencing declining sales?
-- SQ05  |  How concentrated are sales among leading products?
-- SQ06  |  How does purchasing behaviour vary across hours and days?
--
-- Analytical Data Source
--
-- workspace.retail_analytics.vw_sales_enriched
--
-- Reporting Framework
--
-- Period  |  Week Range
-- Full Observation Period  |  1–102
-- Primary Analysis Period  |  50–101
-- Previous Period  |  50–75
-- Current Period  |  76–101
--
-- Currency
--
-- USD

-- Set the working catalog and schema

USE CATALOG workspace;
USE SCHEMA retail_analytics;

-- 1. Reporting Period Validation
--
-- Objective
--
-- Validate historical data coverage and establish comparable reporting periods for sales
-- analysis.
--
-- Validation Criteria
--
-- - Identify incomplete trading weeks.
-- - Assess household participation over time.
-- - Verify transaction coverage.
-- - Establish comparable 26-week reporting periods.

-- Identify weeks with fewer than seven observed days

SELECT
    week_number,

    MIN(transaction_day) AS first_day,
    MAX(transaction_day) AS last_day,

    COUNT(DISTINCT transaction_day)
        AS observed_days,

    COUNT(DISTINCT household_id)
        AS active_households,

    COUNT(DISTINCT basket_id)
        AS total_baskets,

    SUM(sales_value) AS total_sales

FROM vw_sales_enriched

GROUP BY week_number

HAVING COUNT(DISTINCT transaction_day) <> 7

ORDER BY week_number;

-- Assess historical data coverage and panel participation

SELECT
    week_number,

    COUNT(DISTINCT transaction_day)
        AS observed_days,

    COUNT(DISTINCT household_id)
        AS active_households,

    COUNT(DISTINCT basket_id)
        AS total_baskets,

    COUNT(*) AS transaction_lines,

    SUM(sales_value) AS total_sales,

    ROUND(
        SUM(sales_value) / COUNT(DISTINCT basket_id),
        2
    ) AS average_basket_value

FROM vw_sales_enriched

GROUP BY week_number
ORDER BY week_number;

-- Compare coverage across proposed reporting periods

WITH reporting_periods AS (

    SELECT
        *,
        CASE
            WHEN week_number BETWEEN 50 AND 75
                THEN 'Previous Period'

            WHEN week_number BETWEEN 76 AND 101
                THEN 'Current Period'

            ELSE 'Outside Reporting Period'
        END AS reporting_period

    FROM vw_sales_enriched
)

SELECT
    reporting_period,

    MIN(week_number) AS start_week,
    MAX(week_number) AS end_week,

    COUNT(DISTINCT week_number)
        AS total_weeks,

    COUNT(DISTINCT transaction_day)
        AS total_days,

    COUNT(DISTINCT household_id)
        AS active_households,

    COUNT(DISTINCT basket_id)
        AS total_baskets,

    COUNT(DISTINCT store_id)
        AS active_stores,

    COUNT(*) AS transaction_lines,

    SUM(sales_value) AS total_sales

FROM reporting_periods

WHERE reporting_period <> 'Outside Reporting Period'

GROUP BY reporting_period
ORDER BY start_week;

-- Reporting Period Validation — Findings
--
-- - The dataset contains 102 observed weeks.
-- - Week 1 contains five observed days.
-- - Week 102 contains six observed days.
-- - Weeks 50–101 provide 52 complete reporting weeks.
-- - Both comparative periods contain 26 weeks and 182 days.
-- - Early household participation is substantially lower than participation during the
--   selected reporting period.
--
-- Reporting Decision
--
-- Weeks 50–101 will be used as the primary reporting window.
--
-- - Previous Period — Weeks 50–75
-- - Current Period — Weeks 76–101
--
-- Differences in store coverage, seasonal demand and household participation will be
-- considered when interpreting results.

-- 2. Executive Sales Performance KPIs
--
-- Business Objective
--
-- Evaluate overall sales performance and identify changes in household participation,
-- shopping frequency and basket spending.
--
-- Key Performance Indicators
--
-- KPI  |  Definition
-- Recorded Sales  |  Total recorded transaction sales
-- Total Baskets  |  Distinct shopping baskets
-- Active Households  |  Distinct transacting households
-- Active Stores  |  Distinct stores with recorded transactions
-- Average Basket Value  |  Sales divided by baskets
-- Sales per Household  |  Sales divided by active households
-- Basket Frequency  |  Baskets divided by active households
-- Average Weekly Sales  |  Sales divided by observed weeks
-- Average Daily Sales  |  Sales divided by observed days

-- Create reusable period-level sales KPI view

CREATE OR REPLACE TEMP VIEW vw_period_sales_kpis AS

WITH reporting_data AS (

    SELECT
        CASE
            WHEN week_number BETWEEN 50 AND 75
                THEN 1
            WHEN week_number BETWEEN 76 AND 101
                THEN 2
        END AS period_id,

        CASE
            WHEN week_number BETWEEN 50 AND 75
                THEN 'Previous Period'
            WHEN week_number BETWEEN 76 AND 101
                THEN 'Current Period'
        END AS reporting_period,

        household_id,
        basket_id,
        store_id,
        transaction_day,
        week_number,
        sales_value

    FROM vw_sales_enriched
    WHERE week_number BETWEEN 50 AND 101
),

period_summary AS (

    SELECT
        period_id,
        reporting_period,

        COUNT(DISTINCT week_number) AS total_weeks,
        COUNT(DISTINCT transaction_day) AS total_days,
        COUNT(DISTINCT household_id) AS active_households,
        COUNT(DISTINCT basket_id) AS total_baskets,
        COUNT(DISTINCT store_id) AS active_stores,

        COUNT(*) AS transaction_lines,

        SUM(sales_value) AS total_sales

    FROM reporting_data

    GROUP BY period_id, reporting_period
)

SELECT
    *,

    total_sales / NULLIF(total_baskets, 0)
        AS average_basket_value,

    total_sales / NULLIF(active_households, 0)
        AS sales_per_household,

    total_baskets * 1.0 / NULLIF(active_households, 0)
        AS basket_frequency,

    total_sales / NULLIF(total_weeks, 0)
        AS average_weekly_sales,

    total_sales / NULLIF(total_days, 0)
        AS average_daily_sales

FROM period_summary;

-- Compare executive sales KPIs across reporting periods

SELECT
    reporting_period,
    total_sales,
    total_baskets,
    active_households,
    active_stores,
    transaction_lines,

    ROUND(average_basket_value, 2)
        AS average_basket_value,

    ROUND(sales_per_household, 2)
        AS sales_per_household,

    ROUND(basket_frequency, 2)
        AS basket_frequency,

    ROUND(average_weekly_sales, 2)
        AS average_weekly_sales,

    ROUND(average_daily_sales, 2)
        AS average_daily_sales

FROM vw_period_sales_kpis

ORDER BY period_id;

-- 3. Period-over-Period Growth Analysis
--
-- Business Objective
--
-- Quantify changes in key business performance indicators between two consecutive 26-week
-- periods.
--
-- Calculation Method
--
-- Growth Percentage = (Current Period Value - Previous Period Value) ÷ Previous Period Value
-- × 100
--
-- Growth calculations use unrounded KPI values to maintain calculation accuracy.

-- Calculate period-over-period KPI growth

WITH previous_values AS (

    SELECT
        *,

        LAG(total_sales)
            OVER (ORDER BY period_id) AS prev_sales,

        LAG(total_baskets)
            OVER (ORDER BY period_id) AS prev_baskets,

        LAG(active_households)
            OVER (ORDER BY period_id) AS prev_households,

        LAG(active_stores)
            OVER (ORDER BY period_id) AS prev_stores,

        LAG(average_basket_value)
            OVER (ORDER BY period_id) AS prev_basket_value,

        LAG(sales_per_household)
            OVER (ORDER BY period_id) AS prev_sales_per_hh,

        LAG(basket_frequency)
            OVER (ORDER BY period_id) AS prev_frequency

    FROM vw_period_sales_kpis
)

SELECT
    reporting_period,

    ROUND(
        total_sales - prev_sales, 2
    ) AS absolute_sales_change,

    ROUND(
        100.0 * (total_sales - prev_sales)
        / NULLIF(prev_sales, 0), 2
    ) AS sales_growth_pct,

    ROUND(
        100.0 * (total_baskets - prev_baskets)
        / NULLIF(prev_baskets, 0), 2
    ) AS basket_growth_pct,

    ROUND(
        100.0 * (active_households - prev_households)
        / NULLIF(prev_households, 0), 2
    ) AS household_growth_pct,

    ROUND(
        100.0 * (active_stores - prev_stores)
        / NULLIF(prev_stores, 0), 2
    ) AS active_store_growth_pct,

    ROUND(
        100.0 * (average_basket_value - prev_basket_value)
        / NULLIF(prev_basket_value, 0), 2
    ) AS basket_value_growth_pct,

    ROUND(
        100.0 * (sales_per_household - prev_sales_per_hh)
        / NULLIF(prev_sales_per_hh, 0), 2
    ) AS household_spending_growth_pct,

    ROUND(
        100.0 * (basket_frequency - prev_frequency)
        / NULLIF(prev_frequency, 0), 2
    ) AS frequency_growth_pct

FROM previous_values

WHERE period_id = 2;

-- Executive Sales Performance — Key Findings
--
-- KPI  |  Previous Period  |  Current Period  |  Growth
-- Recorded Sales  |  $2,287,199.56  |  $2,345,738.44  |  +2.56%
-- Total Baskets  |  78,685  |  76,313  |  -3.01%
-- Active Households  |  2,407  |  2,424  |  +0.71%
-- Active Stores  |  353  |  334  |  -5.38%
-- Average Basket Value  |  $29.07  |  $30.74  |  +5.75%
-- Sales per Household  |  $950.23  |  $967.71  |  +1.84%
-- Basket Frequency  |  32.69  |  31.48  |  -3.69%
--
-- Business Interpretation
--
-- - Recorded sales increased by $58,538.88.
-- - Higher average basket spending compensated for declining shopping frequency.
-- - Household participation increased marginally.
-- - Average shopping frequency declined despite higher household participation.
-- - Active store coverage decreased by 19 stores.
--
-- Further Investigation
--
-- - Quantify the individual contribution of each sales driver.
-- - Investigate weekly sales performance and volatility.
-- - Identify categories contributing to sales growth.
-- - Evaluate changes in customer purchasing frequency.
-- - Assess the influence of changing store coverage.

-- 4. Sales Growth Decomposition
--
-- Business Objective
--
-- Quantify the financial contribution of household participation, shopping frequency and
-- average basket value to overall sales growth.
--
-- Analytical Framework
--
-- Recorded Sales = Active Households × Basket Frequency × Average Basket Value
--
-- Decomposition Method
--
-- Apply sequential substitution to isolate three components.
--
-- 1. Household Participation Effect
-- 2. Shopping Frequency Effect
-- 3. Average Basket Value Effect
--
-- Validation
--
-- The combined contribution of all three components must reconcile with the actual observed
-- sales difference.
--
-- Methodological Limitation
--
-- Sequential decomposition is order-dependent and provides an arithmetic attribution of
-- sales changes. It does not establish causation.

-- Decompose sales growth into three business drivers

CREATE OR REPLACE TEMP VIEW vw_sales_decomposition AS

WITH period_comparison AS (

    SELECT
        p.active_households AS previous_households,
        c.active_households AS current_households,

        CAST(p.basket_frequency AS DOUBLE)
            AS previous_frequency,

        CAST(c.basket_frequency AS DOUBLE)
            AS current_frequency,

        CAST(p.average_basket_value AS DOUBLE)
            AS previous_basket_value,

        CAST(c.average_basket_value AS DOUBLE)
            AS current_basket_value,

        p.total_sales AS previous_sales,
        c.total_sales AS current_sales

    FROM vw_period_sales_kpis p

    CROSS JOIN vw_period_sales_kpis c

    WHERE p.period_id = 1
      AND c.period_id = 2
),

growth_drivers AS (

    SELECT
        previous_sales,
        current_sales,

        -- Household participation contribution
        (current_households - previous_households)
        * previous_frequency
        * previous_basket_value
            AS household_effect,

        -- Shopping frequency contribution
        current_households
        * (current_frequency - previous_frequency)
        * previous_basket_value
            AS frequency_effect,

        -- Average basket value contribution
        current_households
        * current_frequency
        * (current_basket_value - previous_basket_value)
            AS basket_value_effect

    FROM period_comparison
)

SELECT
    previous_sales,
    current_sales,

    household_effect,
    frequency_effect,
    basket_value_effect,

    household_effect
        + frequency_effect
        + basket_value_effect
        AS calculated_sales_change,

    current_sales - previous_sales
        AS actual_sales_change

FROM growth_drivers;

-- Compare financial contribution of each sales driver

SELECT
    'Household Participation' AS sales_driver,
    ROUND(household_effect, 2)
        AS financial_contribution,

    ROUND(
        100.0 * household_effect
        / NULLIF(actual_sales_change, 0), 2
    ) AS contribution_pct

FROM vw_sales_decomposition

UNION ALL

SELECT
    'Shopping Frequency',
    ROUND(frequency_effect, 2),

    ROUND(
        100.0 * frequency_effect
        / NULLIF(actual_sales_change, 0), 2
    )

FROM vw_sales_decomposition

UNION ALL

SELECT
    'Average Basket Value',
    ROUND(basket_value_effect, 2),

    ROUND(
        100.0 * basket_value_effect
        / NULLIF(actual_sales_change, 0), 2
    )

FROM vw_sales_decomposition;

-- Reconcile calculated and actual sales movements

SELECT
    previous_sales,
    current_sales,

    ROUND(household_effect, 2)
        AS household_effect,

    ROUND(frequency_effect, 2)
        AS frequency_effect,

    ROUND(basket_value_effect, 2)
        AS basket_value_effect,

    ROUND(calculated_sales_change, 2)
        AS calculated_sales_change,

    ROUND(actual_sales_change, 2)
        AS actual_sales_change,

    ROUND(
        calculated_sales_change - actual_sales_change,
        2
    ) AS reconciliation_difference,

    CASE
        WHEN ABS(
            calculated_sales_change - actual_sales_change
        ) < 0.01
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM vw_sales_decomposition;

-- Sales Growth Decomposition — Key Findings
--
-- Sales Driver  |  Financial Contribution  |  Contribution to Net Growth
-- Household Participation  |  $16,153.88  |  27.60%
-- Shopping Frequency  |  -$85,102.69  |  -145.38%
-- Average Basket Value  |  $127,487.69  |  217.78%
-- Net Sales Growth  |  $58,538.88  |  100.00%
--
-- Business Interpretation
--
-- - Average basket value was the largest positive contributor to recorded sales growth.
-- - Declining shopping frequency offset approximately $85,103 of growth under the sequential
--   decomposition.
-- - Increased household participation contributed $16,154.
-- - Holding basket value constant at its previous level would imply a sales decline of
--   approximately $68,949.
--
-- Recommended Business Actions
--
-- - Investigate declining shopping frequency across household segments.
-- - Evaluate customer re-engagement opportunities.
-- - Examine changes in product mix and basket composition.
-- - Monitor whether higher basket spending is sustainable.
--
-- Financial Reconciliation
--
-- The calculated sales movement reconciled with the actual sales movement with a difference
-- of $0.00.
--
-- The decomposition provides order-dependent arithmetic attribution and does not establish
-- causal effects.

-- 5. Weekly Sales Trend and Volatility Analysis
--
-- Business Objective
--
-- Evaluate weekly sales movements, underlying demand trends and deviations from historical
-- performance.
--
-- Analytical Methods
--
-- - Week-over-week growth
-- - Four-week rolling average
-- - Eight-week rolling average
-- - Rolling standard deviation
-- - Sales deviation from historical averages
-- - Identification of unusually high and low sales weeks

-- Aggregate weekly sales performance
-- Include historical weeks for rolling calculations

CREATE OR REPLACE TEMP VIEW vw_weekly_sales_kpis AS

SELECT
    week_number,

    COUNT(DISTINCT transaction_day)
        AS observed_days,

    COUNT(DISTINCT household_id)
        AS active_households,

    COUNT(DISTINCT basket_id)
        AS total_baskets,

    COUNT(DISTINCT store_id)
        AS active_stores,

    COUNT(*) AS transaction_lines,

    SUM(sales_value) AS weekly_sales,

    SUM(sales_value)
        / NULLIF(COUNT(DISTINCT basket_id), 0)
        AS average_basket_value,

    COUNT(DISTINCT basket_id) * 1.0
        / NULLIF(COUNT(DISTINCT household_id), 0)
        AS basket_frequency

FROM vw_sales_enriched

WHERE week_number BETWEEN 42 AND 101

GROUP BY week_number;

-- Calculate weekly growth and rolling sales indicators

CREATE OR REPLACE TEMP VIEW vw_weekly_sales_trends AS

WITH weekly_metrics AS (

    SELECT
        *,

        LAG(weekly_sales)
            OVER (ORDER BY week_number)
            AS previous_week_sales,

        AVG(weekly_sales) OVER (
            ORDER BY week_number
            ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
        ) AS rolling_4_week_sales,

        AVG(weekly_sales) OVER (
            ORDER BY week_number
            ROWS BETWEEN 7 PRECEDING AND CURRENT ROW
        ) AS rolling_8_week_sales,

        AVG(weekly_sales) OVER (
            ORDER BY week_number
            ROWS BETWEEN 8 PRECEDING AND 1 PRECEDING
        ) AS previous_8_week_average,

        STDDEV_SAMP(weekly_sales) OVER (
            ORDER BY week_number
            ROWS BETWEEN 8 PRECEDING AND 1 PRECEDING
        ) AS previous_8_week_stddev

    FROM vw_weekly_sales_kpis
)

SELECT
    *,

    weekly_sales - previous_week_sales
        AS weekly_sales_change,

    100.0 * (weekly_sales - previous_week_sales)
        / NULLIF(previous_week_sales, 0)
        AS wow_growth_pct,

    100.0 * (weekly_sales - previous_8_week_average)
        / NULLIF(previous_8_week_average, 0)
        AS sales_deviation_pct,

    (weekly_sales - previous_8_week_average)
        / NULLIF(previous_8_week_stddev, 0)
        AS sales_z_score

FROM weekly_metrics

WHERE week_number BETWEEN 50 AND 101;

-- Review weekly sales trends and rolling averages

SELECT
    week_number,
    active_households,
    total_baskets,
    active_stores,
    weekly_sales,

    ROUND(average_basket_value, 2)
        AS average_basket_value,

    ROUND(basket_frequency, 2)
        AS basket_frequency,

    ROUND(wow_growth_pct, 2)
        AS wow_growth_pct,

    ROUND(rolling_4_week_sales, 2)
        AS rolling_4_week_sales,

    ROUND(rolling_8_week_sales, 2)
        AS rolling_8_week_sales,

    ROUND(sales_deviation_pct, 2)
        AS sales_deviation_pct,

    ROUND(sales_z_score, 2)
        AS sales_z_score

FROM vw_weekly_sales_trends

ORDER BY week_number;

-- Identify weeks with unusual sales relative
-- to the preceding eight weeks

SELECT
    week_number,
    weekly_sales,
    active_households,
    total_baskets,

    ROUND(average_basket_value, 2)
        AS average_basket_value,

    ROUND(previous_8_week_average, 2)
        AS historical_average,

    ROUND(sales_deviation_pct, 2)
        AS deviation_pct,

    ROUND(sales_z_score, 2)
        AS z_score,

    CASE
        WHEN sales_z_score >= 2
            THEN 'Unusually High Sales'

        WHEN sales_z_score <= -2
            THEN 'Unusually Low Sales'

    END AS performance_flag

FROM vw_weekly_sales_trends

WHERE ABS(sales_z_score) >= 2

ORDER BY ABS(sales_z_score) DESC;

-- Summarize weekly sales performance and volatility

SELECT
    COUNT(*) AS reporting_weeks,

    ROUND(AVG(weekly_sales), 2)
        AS average_weekly_sales,

    MIN(weekly_sales)
        AS lowest_weekly_sales,

    MAX(weekly_sales)
        AS highest_weekly_sales,

    ROUND(STDDEV_SAMP(weekly_sales), 2)
        AS sales_standard_deviation,

    ROUND(
        100.0 * STDDEV_SAMP(weekly_sales)
        / NULLIF(AVG(weekly_sales), 0),
        2
    ) AS coefficient_of_variation_pct,

    COUNT_IF(wow_growth_pct > 0)
        AS positive_growth_weeks,

    COUNT_IF(wow_growth_pct < 0)
        AS negative_growth_weeks,

    COUNT_IF(sales_z_score >= 2)
        AS unusually_high_weeks,

    COUNT_IF(sales_z_score <= -2)
        AS unusually_low_weeks

FROM vw_weekly_sales_trends;

-- Weekly Sales Trend — Key Findings
--
-- Performance Indicator  |  Result
-- Reporting Weeks  |  52
-- Average Weekly Sales  |  $89,094.96
-- Minimum Weekly Sales  |  $77,688.26
-- Maximum Weekly Sales  |  $113,192.87
-- Standard Deviation  |  $6,144.57
-- Coefficient of Variation  |  6.90%
-- Positive Growth Weeks  |  24
-- Negative Growth Weeks  |  28
--
-- Unusual Sales Weeks
--
-- Week  |  Sales Deviation  |  Z-Score
-- 59  |  +13.10%  |  4.80
-- 66  |  -13.86%  |  -3.23
-- 85  |  +14.03%  |  3.07
-- 92  |  +25.02%  |  5.66
--
-- Business Interpretation
--
-- - Three weeks recorded unusually high sales.
-- - One week recorded unusually low sales.
-- - Week 92 generated the highest weekly sales.
-- - Week 66 generated the lowest weekly sales.
-- - Both basket frequency and spending patterns require further investigation at the product
--   category level.
--
-- Analytical Limitations
--
-- The Z-score threshold is an exploratory screening rule. Flagged weeks require further
-- investigation before attributing changes to specific business events.

-- 6. Investigation of Unusual Sales Weeks
--
-- Business Objective
--
-- Identify departments and product categories contributing to unusually high and low weekly
-- sales.
--
-- Analytical Approach
--
-- - Identify unusual weeks using rolling Z-scores.
-- - Calculate departmental sales during each flagged week.
-- - Establish department-specific historical baselines.
-- - Quantify financial deviations from historical performance.
-- - Rank departments by their contribution to sales movements.
-- - Reconcile departmental deviations with total sales changes.

-- Aggregate weekly sales at department level

CREATE OR REPLACE TEMP VIEW vw_weekly_department_sales AS

SELECT
    week_number,
    department,

    COUNT(DISTINCT basket_id)
        AS total_baskets,

    COUNT(DISTINCT household_id)
        AS active_households,

    SUM(sales_value)
        AS department_sales

FROM vw_sales_enriched

WHERE week_number BETWEEN 42 AND 101

GROUP BY
    week_number,
    department;

-- Compare flagged weeks against the preceding
-- eight-week departmental sales baseline

CREATE OR REPLACE TEMP VIEW vw_department_deviations AS

WITH flagged_weeks AS (

    SELECT
        week_number,
        weekly_sales,
        previous_8_week_average,
        sales_z_score

    FROM vw_weekly_sales_trends

    WHERE ABS(sales_z_score) >= 2
),

department_comparison AS (

    SELECT
        f.week_number,
        d.department,

        f.weekly_sales,
        f.previous_8_week_average,
        f.sales_z_score,

        SUM(
            CASE
                WHEN d.week_number = f.week_number
                THEN d.department_sales
                ELSE 0
            END
        ) AS current_department_sales,

        SUM(
            CASE
                WHEN d.week_number < f.week_number
                THEN d.department_sales
                ELSE 0
            END
        ) / 8.0 AS historical_department_sales

    FROM flagged_weeks f

    INNER JOIN vw_weekly_department_sales d
        ON d.week_number BETWEEN
           f.week_number - 8 AND f.week_number

    GROUP BY
        f.week_number,
        d.department,
        f.weekly_sales,
        f.previous_8_week_average,
        f.sales_z_score
)

SELECT
    *,

    current_department_sales
        - historical_department_sales
        AS department_sales_deviation,

    weekly_sales
        - previous_8_week_average
        AS total_sales_deviation,

    100.0 * (
        current_department_sales
        - historical_department_sales
    ) / NULLIF(historical_department_sales, 0)
        AS department_deviation_pct

FROM department_comparison;

-- Identify departments contributing most
-- to the direction of each unusual sales movement

WITH ranked_departments AS (

    SELECT
        *,

        ROW_NUMBER() OVER (
            PARTITION BY week_number
            ORDER BY
                CASE
                    WHEN total_sales_deviation > 0
                    THEN department_sales_deviation
                    ELSE -department_sales_deviation
                END DESC,
                department
        ) AS contribution_rank

    FROM vw_department_deviations
)

SELECT
    week_number,
    department,
    contribution_rank,

    ROUND(current_department_sales, 2)
        AS current_sales,

    ROUND(historical_department_sales, 2)
        AS historical_average,

    ROUND(department_sales_deviation, 2)
        AS sales_difference,

    ROUND(department_deviation_pct, 2)
        AS deviation_pct,

    ROUND(
        100.0 * department_sales_deviation
        / NULLIF(total_sales_deviation, 0),
        2
    ) AS contribution_pct

FROM ranked_departments

WHERE contribution_rank <= 5

ORDER BY
    week_number,
    contribution_rank;

-- Validate department-level attribution
-- against total weekly sales movements

SELECT
    week_number,

    ROUND(MAX(total_sales_deviation), 2)
        AS actual_sales_deviation,

    ROUND(SUM(department_sales_deviation), 2)
        AS calculated_sales_deviation,

    ROUND(
        SUM(department_sales_deviation)
        - MAX(total_sales_deviation),
        2
    ) AS reconciliation_difference,

    CASE
        WHEN ABS(
            SUM(department_sales_deviation)
            - MAX(total_sales_deviation)
        ) < 0.01
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM vw_department_deviations

GROUP BY week_number
ORDER BY week_number;

-- Department-Level Investigation — Key Findings
--
-- Week  |  Sales Deviation  |  Grocery Contribution
-- 59  |  +$11,202.38  |  61.08%
-- 66  |  -$12,504.44  |  50.63%
-- 85  |  +$12,014.42  |  49.92%
-- 92  |  +$22,653.68  |  42.40%
--
-- Business Interpretation
--
-- - Grocery was the largest contributor across all four unusual sales weeks.
-- - Grocery accounted for approximately 42% to 61% of weekly net sales deviations.
-- - Week 66 experienced declines across multiple departments.
-- - The five largest negative department contributions accounted for 86.59% of the net
--   decline in Week 66.
-- - Miscellaneous sales increased by 135.57% against their historical baseline during Week
--   92.
--
-- Financial Reconciliation
--
-- All four departmental sales movements reconciled with their corresponding weekly sales
-- deviations.
--
-- Further Investigation
--
-- - Identify grocery categories contributing to unusual sales.
-- - Investigate the composition of miscellaneous sales.
-- - Evaluate whether purchasing activity or basket spending explains category-level
--   movements.

-- 7. Product Category Investigation
--
-- Business Objective
--
-- Identify product categories contributing to unusual departmental sales movements.
--
-- Analytical Scope
--
-- - Grocery category performance across flagged weeks.
-- - Category-level financial contributions.
-- - Historical eight-week sales comparisons.
-- - Investigation of miscellaneous sales during Week 92.
-- - Category-level financial reconciliation.

-- Compare grocery category sales against
-- the preceding eight-week historical baseline

CREATE OR REPLACE TEMP VIEW vw_grocery_category_deviations AS

WITH weekly_categories AS (

    SELECT
        week_number,
        category,
        SUM(sales_value) AS category_sales

    FROM vw_sales_enriched

    WHERE department = 'GROCERY'
      AND week_number BETWEEN 42 AND 101

    GROUP BY week_number, category
),

category_comparison AS (

    SELECT
        d.week_number,
        c.category,
        d.department_sales_deviation,

        SUM(
            CASE
                WHEN c.week_number = d.week_number
                THEN c.category_sales
                ELSE 0
            END
        ) AS current_category_sales,

        SUM(
            CASE
                WHEN c.week_number < d.week_number
                THEN c.category_sales
                ELSE 0
            END
        ) / 8.0 AS historical_category_sales

    FROM vw_department_deviations d

    INNER JOIN weekly_categories c
        ON c.week_number BETWEEN
           d.week_number - 8 AND d.week_number

    WHERE d.department = 'GROCERY'

    GROUP BY
        d.week_number,
        c.category,
        d.department_sales_deviation
)

SELECT
    *,

    current_category_sales
        - historical_category_sales
        AS category_sales_deviation,

    100.0 * (
        current_category_sales
        - historical_category_sales
    ) / NULLIF(historical_category_sales, 0)
        AS category_deviation_pct

FROM category_comparison;

-- Identify leading grocery category contributors
-- for each unusual sales week

WITH ranked_categories AS (

    SELECT
        *,

        ROW_NUMBER() OVER (
            PARTITION BY week_number
            ORDER BY
                CASE
                    WHEN department_sales_deviation > 0
                    THEN category_sales_deviation
                    ELSE -category_sales_deviation
                END DESC,
                category
        ) AS category_rank

    FROM vw_grocery_category_deviations
)

SELECT
    week_number,
    category_rank,
    category,

    ROUND(current_category_sales, 2)
        AS current_sales,

    ROUND(historical_category_sales, 2)
        AS historical_average,

    ROUND(category_sales_deviation, 2)
        AS sales_difference,

    ROUND(category_deviation_pct, 2)
        AS deviation_pct,

    ROUND(
        100.0 * category_sales_deviation
        / NULLIF(department_sales_deviation, 0),
        2
    ) AS grocery_contribution_pct

FROM ranked_categories

WHERE category_rank <= 5

ORDER BY week_number, category_rank;

-- Investigate miscellaneous sales composition
-- during the highest-performing week

WITH miscellaneous_sales AS (

    SELECT
        category,
        subcategory,
        fuel_flag,
        gift_card_flag,

        SUM(
            CASE
                WHEN week_number = 92
                THEN sales_value
                ELSE 0
            END
        ) AS current_sales,

        SUM(
            CASE
                WHEN week_number BETWEEN 84 AND 91
                THEN sales_value
                ELSE 0
            END
        ) / 8.0 AS historical_sales

    FROM vw_sales_enriched

    WHERE department = 'MISC SALES TRAN'
      AND week_number BETWEEN 84 AND 92

    GROUP BY
        category,
        subcategory,
        fuel_flag,
        gift_card_flag
)

SELECT
    category,
    subcategory,
    fuel_flag,
    gift_card_flag,

    ROUND(current_sales, 2)
        AS current_sales,

    ROUND(historical_sales, 2)
        AS historical_average,

    ROUND(current_sales - historical_sales, 2)
        AS sales_difference,

    ROUND(
        100.0 * (current_sales - historical_sales)
        / NULLIF(historical_sales, 0),
        2
    ) AS growth_pct

FROM miscellaneous_sales

ORDER BY sales_difference DESC;

-- Reconcile category-level contributions
-- with grocery department sales deviations

SELECT
    week_number,

    ROUND(MAX(department_sales_deviation), 2)
        AS department_deviation,

    ROUND(SUM(category_sales_deviation), 2)
        AS category_deviation,

    ROUND(
        SUM(category_sales_deviation)
        - MAX(department_sales_deviation),
        2
    ) AS reconciliation_difference,

    CASE
        WHEN ABS(
            SUM(category_sales_deviation)
            - MAX(department_sales_deviation)
        ) < 0.01
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM vw_grocery_category_deviations

GROUP BY week_number
ORDER BY week_number;

-- Product Category Investigation — Key Findings
--
-- Grocery Category Performance
--
-- Week  |  Leading Category  |  Sales Deviation
-- 59  |  Frozen Pizza  |  +$739.52
-- 66  |  Soft Drinks  |  -$894.84
-- 85  |  Frozen Pizza  |  +$393.49
-- 92  |  Soft Drinks  |  +$1,288.05
--
-- - Frozen pizza recorded the largest positive grocery contribution during Weeks 59 and 85.
-- - Soft drinks contributed significantly to both positive and negative weekly sales
--   movements.
-- - Baking needs recorded 127.27% growth during Week 92.
-- - Domestic wine recorded 75.40% growth during Week 92.
--
-- Week 92 Miscellaneous Sales Investigation
--
-- - Gift card sales reached $2,443.41.
-- - Gift card sales increased by approximately $2,103.68 against the preceding eight-week
--   average.
-- - Gift card activity accounted for approximately 99.14% of the net miscellaneous sales
--   increase.
-- - Gasoline sales within this department declined by 16.88%.
--
-- Business Recommendations
--
-- - Separate gift card activity from merchandise demand reporting.
-- - Investigate promotional activity associated with soft drinks.
-- - Monitor categories exhibiting substantial sales fluctuations.
-- - Avoid attributing sales movements to calendar events without supporting evidence.
--
-- Reconciliation
--
-- All category-level sales deviations reconciled successfully with departmental sales
-- movements.

-- 8. Department Performance and Sales Contribution
--
-- Business Objective
--
-- Evaluate department-level commercial performance and identify departments contributing to
-- overall sales growth and decline.
--
-- Analytical Metrics
--
-- - Recorded sales
-- - Sales contribution
-- - Department sales ranking
-- - Household penetration
-- - Basket penetration
-- - Period-over-period growth
-- - Absolute sales contribution to growth

-- Calculate department-level commercial performance
-- across the primary reporting period

CREATE OR REPLACE TEMP VIEW vw_department_performance AS

WITH department_metrics AS (

    SELECT
        department,

        COUNT(DISTINCT household_id)
            AS purchasing_households,

        COUNT(DISTINCT basket_id)
            AS department_baskets,

        COUNT(DISTINCT product_id)
            AS unique_products,

        SUM(sales_value)
            AS total_sales,

        SUM(
            CASE
                WHEN week_number BETWEEN 50 AND 75
                THEN sales_value
                ELSE 0
            END
        ) AS previous_sales,

        SUM(
            CASE
                WHEN week_number BETWEEN 76 AND 101
                THEN sales_value
                ELSE 0
            END
        ) AS current_sales

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101

    GROUP BY department
),

overall_metrics AS (

    SELECT
        COUNT(DISTINCT household_id)
            AS total_households,

        COUNT(DISTINCT basket_id)
            AS total_baskets

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101
)

SELECT
    d.*,

    DENSE_RANK() OVER (
        ORDER BY d.total_sales DESC
    ) AS sales_rank,

    100.0 * d.total_sales
        / NULLIF(SUM(d.total_sales) OVER (), 0)
        AS sales_contribution_pct,

    100.0 * d.purchasing_households
        / NULLIF(o.total_households, 0)
        AS household_penetration_pct,

    100.0 * d.department_baskets
        / NULLIF(o.total_baskets, 0)
        AS basket_penetration_pct,

    d.current_sales - d.previous_sales
        AS absolute_sales_change,

    100.0 * (d.current_sales - d.previous_sales)
        / NULLIF(d.previous_sales, 0)
        AS sales_growth_pct

FROM department_metrics d
CROSS JOIN overall_metrics o;

-- Rank departments by recorded sales and contribution

SELECT
    sales_rank,
    department,
    total_sales,
    unique_products,
    purchasing_households,
    department_baskets,

    ROUND(sales_contribution_pct, 2)
        AS sales_contribution_pct,

    ROUND(household_penetration_pct, 2)
        AS household_penetration_pct,

    ROUND(basket_penetration_pct, 2)
        AS basket_penetration_pct

FROM vw_department_performance

ORDER BY sales_rank, department;

-- Identify departments supporting or offsetting sales growth

SELECT
    department,
    previous_sales,
    current_sales,
    absolute_sales_change,

    ROUND(sales_growth_pct, 2)
        AS sales_growth_pct,

    ROUND(
        100.0 * absolute_sales_change
        / NULLIF(SUM(absolute_sales_change) OVER (), 0),
        2
    ) AS contribution_to_growth_pct,

    CASE
        WHEN previous_sales = 0 AND current_sales > 0
            THEN 'New Sales Activity'

        WHEN absolute_sales_change > 0
            THEN 'Growing'

        WHEN absolute_sales_change < 0
            THEN 'Declining'

        ELSE 'Stable'
    END AS performance_status

FROM vw_department_performance

ORDER BY absolute_sales_change DESC;

-- Reconcile departmental sales with executive KPIs

SELECT
    COUNT(*) AS total_departments,

    SUM(previous_sales) AS previous_period_sales,

    SUM(current_sales) AS current_period_sales,

    SUM(total_sales) AS total_recorded_sales,

    SUM(absolute_sales_change) AS net_sales_change,

    ROUND(
        SUM(sales_contribution_pct), 2
    ) AS total_contribution_pct,

    CASE
        WHEN SUM(previous_sales) = 2287199.56
         AND SUM(current_sales) = 2345738.44
         AND SUM(absolute_sales_change) = 58538.88
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM vw_department_performance;

-- Department Performance — Key Findings
--
-- Sales Concentration
--
-- - Five departments contributed 84.23% of recorded sales.
-- - Grocery accounted for 50.41% of total recorded sales.
-- - Grocery and Drug GM collectively accounted for 63.39% of recorded sales.
--
-- Growth Contribution
--
-- Department  |  Sales Change
-- Grocery  |  +$69,874.17
-- Drug GM  |  +$25,054.23
-- Remaining Departments  |  -$36,389.52
-- Net Sales Growth  |  +$58,538.88
--
-- Department Performance Distribution
--
-- - 20 departments recorded sales growth.
-- - 14 departments recorded declining sales.
-- - Three departments recorded new sales activity.
-- - One department remained stable.
--
-- Business Interpretation
--
-- - Overall sales growth was concentrated in Grocery and Drug GM.
-- - The remaining 36 departments collectively recorded declining sales.
-- - Kiosk Gas experienced the largest absolute decline, followed by Produce and Packaged
--   Meat.
-- - Grocery appeared in 77.79% of recorded baskets.
--
-- Business Recommendations
--
-- - Investigate declining sales in Produce and Packaged Meat.
-- - Evaluate fuel performance separately from merchandise.
-- - Identify cross-selling opportunities involving Grocery.
-- - Monitor dependence on leading departments.
--
-- Reconciliation
--
-- Department-level sales reconciled with executive KPIs with zero financial discrepancy.

-- 9. Product Sales Concentration and ABC Classification
--
-- Business Objective
--
-- Evaluate the concentration of recorded sales across products and identify commercially
-- significant products.
--
-- Analytical Methods
--
-- - Product-level sales aggregation
-- - Product sales ranking
-- - Cumulative sales contribution
-- - Pareto analysis
-- - ABC product classification
--
-- Classification Rules
--
-- Class  |  Cumulative Sales Coverage
-- A  |  First 80%
-- B  |  Next 15%
-- C  |  Remaining 5%
--
-- Analytical Scope
--
-- - Reporting weeks 50–101.
-- - Include products with positive aggregate recorded sales.
-- - Rank products by descending sales.
-- - Use product ID as a deterministic ranking tie-breaker.
-- - Include the threshold-crossing product in the earlier class.
-- - Evaluate overall and grocery-specific concentration separately.

-- Calculate product-level sales concentration
-- and cumulative sales contribution

CREATE OR REPLACE TEMP VIEW vw_product_pareto AS

WITH product_sales AS (

    SELECT
        product_id,
        department,
        category,
        subcategory,
        brand,
        fuel_flag,
        gift_card_flag,

        COUNT(DISTINCT household_id)
            AS purchasing_households,

        COUNT(DISTINCT basket_id)
            AS total_baskets,

        SUM(sales_value) AS product_sales

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101

    GROUP BY
        product_id,
        department,
        category,
        subcategory,
        brand,
        fuel_flag,
        gift_card_flag

    HAVING SUM(sales_value) > 0
),

ranked_products AS (

    SELECT
        *,

        ROW_NUMBER() OVER (
            ORDER BY product_sales DESC, product_id
        ) AS product_rank,

        COUNT(*) OVER ()
            AS total_products,

        SUM(product_sales) OVER ()
            AS overall_sales,

        SUM(product_sales) OVER (
            ORDER BY product_sales DESC, product_id
            ROWS BETWEEN UNBOUNDED PRECEDING
            AND CURRENT ROW
        ) AS cumulative_sales

    FROM product_sales
)

SELECT
    *,

    100.0 * product_sales
        / NULLIF(overall_sales, 0)
        AS sales_contribution_pct,

    100.0 * cumulative_sales
        / NULLIF(overall_sales, 0)
        AS cumulative_sales_pct,

    100.0 * product_rank
        / NULLIF(total_products, 0)
        AS cumulative_product_pct,

    CASE
        WHEN cumulative_sales - product_sales
             < overall_sales * 0.80
            THEN 'A'

        WHEN cumulative_sales - product_sales
             < overall_sales * 0.95
            THEN 'B'

        ELSE 'C'
    END AS abc_class

FROM ranked_products;

-- Identify products generating the highest recorded sales

SELECT
    product_rank,
    product_id,
    department,
    category,
    subcategory,
    brand,
    fuel_flag,
    gift_card_flag,
    purchasing_households,
    total_baskets,
    product_sales,

    ROUND(sales_contribution_pct, 4)
        AS sales_contribution_pct,

    ROUND(cumulative_sales_pct, 2)
        AS cumulative_sales_pct,

    abc_class

FROM vw_product_pareto

ORDER BY product_rank

LIMIT 20;

-- Measure actual sales concentration
-- across leading product groups

SELECT
    COUNT(*) AS total_products,

    ROUND(SUM(product_sales), 2)
        AS total_sales,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN product_rank <= 10
                THEN product_sales
                ELSE 0
            END
        ) / SUM(product_sales), 2
    ) AS top_10_products_sales_pct,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN product_rank <= CEIL(total_products * 0.01)
                THEN product_sales
                ELSE 0
            END
        ) / SUM(product_sales), 2
    ) AS top_1_pct_sales,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN product_rank <= CEIL(total_products * 0.05)
                THEN product_sales
                ELSE 0
            END
        ) / SUM(product_sales), 2
    ) AS top_5_pct_sales,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN product_rank <= CEIL(total_products * 0.10)
                THEN product_sales
                ELSE 0
            END
        ) / SUM(product_sales), 2
    ) AS top_10_pct_sales,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN product_rank <= CEIL(total_products * 0.20)
                THEN product_sales
                ELSE 0
            END
        ) / SUM(product_sales), 2
    ) AS top_20_pct_sales

FROM vw_product_pareto;

-- Identify the minimum number of products
-- required to reach 80% of recorded sales

SELECT
    product_rank AS products_required,

    total_products,

    ROUND(cumulative_product_pct, 2)
        AS products_required_pct,

    ROUND(cumulative_sales, 2)
        AS cumulative_sales,

    ROUND(cumulative_sales_pct, 4)
        AS cumulative_sales_pct

FROM vw_product_pareto

WHERE cumulative_sales >= overall_sales * 0.80

ORDER BY product_rank

LIMIT 1;

-- Analyze sales concentration across ABC classes

SELECT
    abc_class,

    COUNT(*) AS product_count,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (), 2
    ) AS product_percentage,

    SUM(product_sales) AS total_sales,

    ROUND(
        100.0 * SUM(product_sales)
        / SUM(SUM(product_sales)) OVER (), 2
    ) AS sales_percentage,

    ROUND(AVG(product_sales), 2)
        AS average_sales_per_product,

    MIN(product_sales) AS minimum_product_sales,

    MAX(product_sales) AS maximum_product_sales

FROM vw_product_pareto

GROUP BY abc_class

ORDER BY abc_class;

-- Validate product uniqueness and sales preservation

SELECT
    COUNT(*) AS total_product_records,

    COUNT(DISTINCT product_id)
        AS unique_products,

    SUM(product_sales) AS total_recorded_sales,

    ROUND(MAX(cumulative_sales_pct), 2)
        AS final_cumulative_pct,

    SUM(product_sales) - 4632938.00
        AS sales_difference,

    CASE
        WHEN COUNT(*) = COUNT(DISTINCT product_id)
         AND SUM(product_sales) = 4632938.00
         AND ROUND(MAX(cumulative_sales_pct), 2) = 100
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_product_pareto;

-- Product Sales Concentration — Key Findings
--
-- Pareto Analysis
--
-- Product Group  |  Sales Contribution
-- Top 1%  |  34.80%
-- Top 5%  |  57.34%
-- Top 10%  |  70.45%
-- Top 20%  |  83.92%
--
-- Approximately 16.22% of products generated 80% of recorded sales during the reporting
-- period.
--
-- ABC Classification
--
-- Class  |  Products  |  Product Share  |  Sales Share
-- A  |  10,859  |  16.22%  |  80%
-- B  |  17,569  |  26.24%  |  15%
-- C  |  38,529  |  57.54%  |  5%
--
-- Business Interpretation
--
-- - Recorded sales are concentrated among a relatively small proportion of products.
-- - Class C represents 57.54% of products while contributing approximately 5% of recorded
--   sales.
-- - Four fuel products accounted for 78.66% of sales generated by the top ten products.
--
-- Business Recommendations
--
-- - Prioritize performance monitoring for Class A products.
-- - Evaluate cross-selling opportunities for Class B products.
-- - Review low-performing product assortments using additional profitability and inventory
--   information.
-- - Evaluate grocery product concentration separately due to the influence of fuel
--   transactions.
--
-- Financial Reconciliation
--
-- Product-level recorded sales reconciled with the reporting period baseline of
-- $4,632,938.00.

-- 10. Grocery Product Sales Concentration
--
-- Business Objective
--
-- Evaluate product sales concentration within eligible grocery purchases and compare the
-- results against overall retail sales concentration.
--
-- Eligibility Criteria
--
-- - Reporting weeks 50–101.
-- - Grocery department only.
-- - Positive transaction quantity.
-- - Positive recorded sales.
-- - Exclude miscellaneous and unclassified grocery items.
--
-- Analytical Approach
--
-- - Rank grocery products by recorded sales.
-- - Calculate cumulative sales contribution.
-- - Perform grocery-specific ABC classification.
-- - Compare overall and grocery-specific concentration.

-- Calculate grocery-specific product concentration

CREATE OR REPLACE TEMP VIEW vw_grocery_pareto AS

WITH grocery_sales AS (

    SELECT
        product_id,
        category,
        subcategory,
        brand,

        COUNT(DISTINCT household_id)
            AS purchasing_households,

        COUNT(DISTINCT basket_id)
            AS total_baskets,

        SUM(sales_value) AS product_sales

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101
      AND grocery_purchase_flag = 1

    GROUP BY
        product_id,
        category,
        subcategory,
        brand
),

ranked_products AS (

    SELECT
        *,

        ROW_NUMBER() OVER (
            ORDER BY product_sales DESC, product_id
        ) AS product_rank,

        COUNT(*) OVER ()
            AS total_products,

        SUM(product_sales) OVER ()
            AS overall_sales,

        SUM(product_sales) OVER (
            ORDER BY product_sales DESC, product_id
            ROWS BETWEEN UNBOUNDED PRECEDING
            AND CURRENT ROW
        ) AS cumulative_sales

    FROM grocery_sales
)

SELECT
    *,

    100.0 * product_sales
        / NULLIF(overall_sales, 0)
        AS sales_contribution_pct,

    100.0 * cumulative_sales
        / NULLIF(overall_sales, 0)
        AS cumulative_sales_pct,

    100.0 * product_rank
        / NULLIF(total_products, 0)
        AS cumulative_product_pct,

    CASE
        WHEN cumulative_sales - product_sales
             < overall_sales * 0.80
            THEN 'A'

        WHEN cumulative_sales - product_sales
             < overall_sales * 0.95
            THEN 'B'

        ELSE 'C'
    END AS abc_class

FROM ranked_products;

-- Identify commercially significant grocery products

SELECT
    product_rank,
    product_id,
    category,
    subcategory,
    brand,
    purchasing_households,
    total_baskets,
    product_sales,

    ROUND(sales_contribution_pct, 4)
        AS sales_contribution_pct,

    ROUND(cumulative_sales_pct, 2)
        AS cumulative_sales_pct,

    abc_class

FROM vw_grocery_pareto

ORDER BY product_rank
LIMIT 20;

-- Compare overall retail and grocery-specific
-- product sales concentration

WITH combined_pareto AS (

    SELECT
        'Overall Retail' AS analysis_type,
        product_rank,
        total_products,
        product_sales,
        overall_sales,
        cumulative_sales

    FROM vw_product_pareto

    UNION ALL

    SELECT
        'Grocery Only',
        product_rank,
        total_products,
        product_sales,
        overall_sales,
        cumulative_sales

    FROM vw_grocery_pareto
)

SELECT
    analysis_type,

    COUNT(*) AS total_products,

    SUM(product_sales) AS total_sales,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN product_rank <= 10
                THEN product_sales
                ELSE 0
            END
        ) / SUM(product_sales), 2
    ) AS top_10_products_sales_pct,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN product_rank <= CEIL(total_products * 0.10)
                THEN product_sales
                ELSE 0
            END
        ) / SUM(product_sales), 2
    ) AS top_10_pct_sales,

    ROUND(
        100.0 * SUM(
            CASE
                WHEN product_rank <= CEIL(total_products * 0.20)
                THEN product_sales
                ELSE 0
            END
        ) / SUM(product_sales), 2
    ) AS top_20_pct_sales,

    MIN(
        CASE
            WHEN cumulative_sales >= overall_sales * 0.80
            THEN product_rank
        END
    ) AS products_required_for_80_pct,

    ROUND(
        100.0 * MIN(
            CASE
                WHEN cumulative_sales >= overall_sales * 0.80
                THEN product_rank
            END
        ) / COUNT(*), 2
    ) AS product_share_for_80_pct

FROM combined_pareto

GROUP BY analysis_type;

-- Evaluate grocery assortment concentration

SELECT
    abc_class,

    COUNT(*) AS product_count,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (), 2
    ) AS product_percentage,

    SUM(product_sales) AS total_sales,

    ROUND(
        100.0 * SUM(product_sales)
        / SUM(SUM(product_sales)) OVER (), 2
    ) AS sales_percentage,

    ROUND(AVG(product_sales), 2)
        AS average_sales_per_product

FROM vw_grocery_pareto

GROUP BY abc_class
ORDER BY abc_class;

-- Reconcile grocery Pareto sales with eligible
-- grocery transactions from the analytical view

WITH original_grocery AS (

    SELECT
        COUNT(DISTINCT product_id)
            AS original_products,

        SUM(sales_value) AS original_sales

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101
      AND grocery_purchase_flag = 1
),

pareto_grocery AS (

    SELECT
        COUNT(*) AS pareto_products,
        SUM(product_sales) AS pareto_sales

    FROM vw_grocery_pareto
)

SELECT
    o.original_products,
    p.pareto_products,
    o.original_sales,
    p.pareto_sales,

    p.pareto_sales - o.original_sales
        AS sales_difference,

    CASE
        WHEN o.original_products = p.pareto_products
         AND o.original_sales = p.pareto_sales
        THEN 'PASS'
        ELSE 'FAIL'
    END AS reconciliation_status

FROM original_grocery o
CROSS JOIN pareto_grocery p;

-- Grocery Product Concentration — Key Findings
--
-- Overall Retail vs Grocery
--
-- Metric  |  Overall Retail  |  Grocery
-- Total Products  |  66,957  |  28,795
-- Top 10 Products Sales Share  |  10.29%  |  4.81%
-- Top 10% Products Sales Share  |  70.45%  |  59.42%
-- Top 20% Products Sales Share  |  83.92%  |  77.15%
-- Product Share Generating 80% of Sales  |  16.22%  |  22.30%
--
-- Business Interpretation
--
-- - Grocery sales exhibit lower product concentration than overall retail sales.
-- - Approximately 22.30% of eligible grocery products generated 80% of grocery purchase
--   sales.
-- - Class C grocery products represented 55.52% of the eligible assortment and generated 5%
--   of sales.
-- - Six private-label milk products accounted for 69.48% of sales among the top ten grocery
--   products.
--
-- Business Recommendations
--
-- - Prioritize availability monitoring for leading grocery products.
-- - Evaluate private-label performance across categories.
-- - Review low-contribution assortment using additional profitability and inventory
--   information.
-- - Maintain separate concentration reporting for grocery and overall retail activity.
--
-- Financial Reconciliation
--
-- Eligible grocery sales reconciled successfully with the analytical sales dataset.
--
-- Total eligible grocery sales — $2,333,233.75. Sales discrepancy — $0.00.

-- 11. Declining Product Category Analysis
--
-- Business Objective
--
-- Identify product categories experiencing declining sales and evaluate the underlying
-- commercial drivers.
--
-- Analytical Metrics
--
-- - Previous and current period sales
-- - Absolute sales movement
-- - Percentage sales growth
-- - Category household participation
-- - Category basket count
-- - Average category spending per basket
-- - Contribution to total category declines
--
-- Analytical Approach
--
-- Compare consecutive 26-week reporting periods and prioritize categories according to their
-- absolute financial decline.

-- Evaluate category performance across reporting periods

CREATE OR REPLACE TEMP VIEW vw_category_performance AS

WITH category_metrics AS (

    SELECT
        department,
        category,

        SUM(
            CASE
                WHEN week_number BETWEEN 50 AND 75
                THEN sales_value
                ELSE 0
            END
        ) AS previous_sales,

        SUM(
            CASE
                WHEN week_number BETWEEN 76 AND 101
                THEN sales_value
                ELSE 0
            END
        ) AS current_sales,

        COUNT(DISTINCT CASE
            WHEN week_number BETWEEN 50 AND 75
            THEN household_id
        END) AS previous_households,

        COUNT(DISTINCT CASE
            WHEN week_number BETWEEN 76 AND 101
            THEN household_id
        END) AS current_households,

        COUNT(DISTINCT CASE
            WHEN week_number BETWEEN 50 AND 75
            THEN basket_id
        END) AS previous_baskets,

        COUNT(DISTINCT CASE
            WHEN week_number BETWEEN 76 AND 101
            THEN basket_id
        END) AS current_baskets

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101

    GROUP BY department, category
)

SELECT
    *,

    current_sales - previous_sales
        AS absolute_sales_change,

    100.0 * (current_sales - previous_sales)
        / NULLIF(previous_sales, 0)
        AS sales_growth_pct,

    100.0 * (current_households - previous_households)
        / NULLIF(previous_households, 0)
        AS household_growth_pct,

    100.0 * (current_baskets - previous_baskets)
        / NULLIF(previous_baskets, 0)
        AS basket_growth_pct,

    previous_sales / NULLIF(previous_baskets, 0)
        AS previous_category_spend,

    current_sales / NULLIF(current_baskets, 0)
        AS current_category_spend,

    CASE
        WHEN previous_sales = 0 AND current_sales > 0
            THEN 'New Sales Activity'

        WHEN previous_sales > 0 AND current_sales = 0
            THEN 'No Current Sales'

        WHEN current_sales > previous_sales
            THEN 'Growing'

        WHEN current_sales < previous_sales
            THEN 'Declining'

        ELSE 'Stable'
    END AS performance_status

FROM category_metrics;

-- Summarize growing and declining categories

SELECT
    performance_status,

    COUNT(*) AS total_categories,

    SUM(previous_sales) AS previous_sales,

    SUM(current_sales) AS current_sales,

    SUM(absolute_sales_change) AS net_sales_change,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (),
        2
    ) AS category_percentage

FROM vw_category_performance

GROUP BY performance_status
ORDER BY net_sales_change DESC;

-- Rank categories by absolute financial decline

SELECT
    ROW_NUMBER() OVER (
        ORDER BY absolute_sales_change,
                 department,
                 category
    ) AS decline_rank,

    department,
    category,
    previous_sales,
    current_sales,
    absolute_sales_change,

    ROUND(sales_growth_pct, 2)
        AS sales_growth_pct,

    ROUND(household_growth_pct, 2)
        AS household_growth_pct,

    ROUND(basket_growth_pct, 2)
        AS basket_growth_pct,

    ROUND(previous_category_spend, 2)
        AS previous_spend_per_basket,

    ROUND(current_category_spend, 2)
        AS current_spend_per_basket,

    ROUND(
        100.0 * ABS(absolute_sales_change)
        / SUM(ABS(absolute_sales_change)) OVER (),
        2
    ) AS contribution_to_total_decline_pct

FROM vw_category_performance

WHERE absolute_sales_change < 0

ORDER BY decline_rank
LIMIT 15;

-- Identify categories generating the largest sales gains

SELECT
    ROW_NUMBER() OVER (
        ORDER BY absolute_sales_change DESC,
                 department,
                 category
    ) AS growth_rank,

    department,
    category,
    previous_sales,
    current_sales,
    absolute_sales_change,

    ROUND(sales_growth_pct, 2)
        AS sales_growth_pct,

    ROUND(household_growth_pct, 2)
        AS household_growth_pct,

    ROUND(basket_growth_pct, 2)
        AS basket_growth_pct,

    ROUND(
        100.0 * absolute_sales_change
        / SUM(absolute_sales_change) OVER (),
        2
    ) AS contribution_to_total_growth_pct

FROM vw_category_performance

WHERE absolute_sales_change > 0

ORDER BY growth_rank
LIMIT 15;

-- Quantify gross category gains and losses
-- and reconcile against overall sales growth

SELECT
    COUNT(*) AS total_department_category_pairs,

    SUM(previous_sales) AS previous_period_sales,

    SUM(current_sales) AS current_period_sales,

    SUM(
        CASE
            WHEN absolute_sales_change > 0
            THEN absolute_sales_change
            ELSE 0
        END
    ) AS gross_sales_gains,

    SUM(
        CASE
            WHEN absolute_sales_change < 0
            THEN absolute_sales_change
            ELSE 0
        END
    ) AS gross_sales_losses,

    SUM(absolute_sales_change)
        AS net_sales_growth,

    CASE
        WHEN SUM(previous_sales) = 2287199.56
         AND SUM(current_sales) = 2345738.44
         AND SUM(absolute_sales_change) = 58538.88
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_category_performance;

-- Category Performance — Key Findings
--
-- Financial Performance
--
-- Metric  |  Amount
-- Gross Category Sales Gains  |  $197,961.77
-- Gross Category Sales Losses  |  -$139,422.89
-- Net Sales Growth  |  $58,538.88
--
-- Approximately 70.43% of gross category sales gains were offset by declining category
-- performance.
--
-- Performance Distribution
--
-- - 209 department-category combinations recorded growth.
-- - 111 recorded declining sales.
-- - 14 recorded no current-period sales.
-- - 12 recorded new sales activity.
-- - One remained stable.
--
-- Business Interpretation
--
-- - Soup generated the largest absolute sales increase.
-- - Kiosk Gas recorded the largest absolute category decline.
-- - Soft drinks declined by $9,626.10.
-- - Beef experienced lower sales despite increased household participation.
-- - Growth in soup, turkey, baking products and seasonal merchandise coincided with declines
--   in several warm-weather categories.
--
-- Business Recommendations
--
-- - Investigate soft drink and beef purchasing frequency.
-- - Evaluate seasonal purchasing patterns before taking corrective action on declining
--   categories.
-- - Prioritize absolute financial impact alongside percentage growth.
-- - Review category performance using comparable seasonal periods where additional
--   historical data permits.
--
-- Analytical Limitation
--
-- Consecutive 26-week comparisons may be influenced by seasonality, product availability,
-- pricing and changes in household participation.
--
-- Financial Reconciliation
--
-- Category-level sales movements reconciled with overall sales growth with zero financial
-- discrepancy.

-- 12. Customer Shopping Pattern Analysis
--
-- Business Objective
--
-- Identify peak shopping hours, purchasing patterns and differences in basket spending
-- across time periods.
--
-- Analytical Metrics
--
-- - Hourly recorded sales
-- - Shopping basket volume
-- - Active households
-- - Average basket value
-- - Sales contribution by time of day
-- - Relative day-of-week purchasing patterns
--
-- Analytical Scope
--
-- - Reporting weeks 50–101.
-- - Transaction times represented in 24-hour format.
-- - Shopping activity measured at basket level.
-- - Relative weekly day positions used because actual calendar dates are unavailable.

-- Verify that each basket has consistent
-- household, store, day and transaction time

WITH basket_validation AS (

    SELECT
        basket_id,

        COUNT(DISTINCT household_id)
            AS household_count,

        COUNT(DISTINCT store_id)
            AS store_count,

        COUNT(DISTINCT transaction_day)
            AS day_count,

        COUNT(DISTINCT transaction_time)
            AS time_count,

        COUNT(DISTINCT transaction_hour)
            AS hour_count

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101

    GROUP BY basket_id
)

SELECT
    COUNT(*) AS total_baskets,

    COUNT_IF(household_count > 1)
        AS multiple_household_baskets,

    COUNT_IF(store_count > 1)
        AS multiple_store_baskets,

    COUNT_IF(day_count > 1)
        AS multiple_day_baskets,

    COUNT_IF(time_count > 1)
        AS multiple_time_baskets,

    COUNT_IF(hour_count > 1)
        AS multiple_hour_baskets

FROM basket_validation;

-- Establish the position of each transaction day
-- within its observed reporting week

WITH distinct_days AS (

    SELECT DISTINCT
        week_number,
        transaction_day

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101
),

weekly_day_mapping AS (

    SELECT
        week_number,
        transaction_day,

        ROW_NUMBER() OVER (
            PARTITION BY week_number
            ORDER BY transaction_day
        ) AS relative_day

    FROM distinct_days
)

SELECT
    relative_day,

    COUNT(*) AS observed_days,

    COUNT(DISTINCT week_number)
        AS observed_weeks,

    MIN(transaction_day)
        AS earliest_observed_day,

    MAX(transaction_day)
        AS latest_observed_day

FROM weekly_day_mapping

GROUP BY relative_day
ORDER BY relative_day;

-- Inspect observed shopping activity across all hours

SELECT
    transaction_hour,

    COUNT(*) AS transaction_lines,

    COUNT(DISTINCT basket_id)
        AS total_baskets,

    COUNT(DISTINCT household_id)
        AS active_households,

    COUNT(DISTINCT store_id)
        AS active_stores,

    SUM(sales_value) AS recorded_sales

FROM vw_sales_enriched

WHERE week_number BETWEEN 50 AND 101

GROUP BY transaction_hour

ORDER BY transaction_hour;

-- 12.1 Basket-Level Shopping Analysis
--
-- Validation Findings
--
-- - Total shopping baskets — 154,998
-- - No household inconsistencies within baskets.
-- - No store inconsistencies within baskets.
-- - No transaction date or time inconsistencies.
-- - All seven relative day positions contain 52 observations.
--
-- Analytical Objective
--
-- Transform transaction-level data into basket-level shopping records to evaluate purchasing
-- behaviour, shopping intensity and spending patterns.
--
-- Expected Grain
--
-- One record per shopping basket.

-- Create basket-level analytical dataset

CREATE OR REPLACE TEMP VIEW vw_shopping_baskets AS

WITH basket_summary AS (

    SELECT
        basket_id,
        household_id,
        store_id,
        transaction_day,
        week_number,
        transaction_hour,

        COUNT(*) AS transaction_lines,

        COUNT(DISTINCT product_id)
            AS unique_products,

        COUNT(DISTINCT category)
            AS unique_categories,

        SUM(sales_value) AS basket_value,

        MAX(retail_discount_flag)
            AS discounted_basket_flag,

        MAX(coupon_discount_flag)
            AS coupon_basket_flag,

        MAX(positive_purchase_flag)
            AS positive_purchase_basket_flag,

        MAX(grocery_purchase_flag)
            AS grocery_basket_flag,

        MAX(fuel_flag) AS fuel_basket_flag

    FROM vw_sales_enriched

    WHERE week_number BETWEEN 50 AND 101

    GROUP BY
        basket_id,
        household_id,
        store_id,
        transaction_day,
        week_number,
        transaction_hour
)

SELECT
    *,

    DENSE_RANK() OVER (
        PARTITION BY week_number
        ORDER BY transaction_day
    ) AS relative_day,

    CASE
        WHEN transaction_hour BETWEEN 0 AND 5
            THEN '01 - Overnight'

        WHEN transaction_hour BETWEEN 6 AND 11
            THEN '02 - Morning'

        WHEN transaction_hour BETWEEN 12 AND 15
            THEN '03 - Afternoon'

        WHEN transaction_hour BETWEEN 16 AND 19
            THEN '04 - Evening'

        ELSE '05 - Night'
    END AS shopping_period

FROM basket_summary;

-- Validate basket uniqueness and financial preservation

SELECT
    COUNT(*) AS total_baskets,

    COUNT(DISTINCT basket_id)
        AS unique_baskets,

    COUNT(DISTINCT household_id)
        AS unique_households,

    SUM(transaction_lines)
        AS original_transaction_lines,

    SUM(basket_value)
        AS total_sales,

    COUNT(DISTINCT relative_day)
        AS relative_days,

    CASE
        WHEN COUNT(*) = 154998
         AND COUNT(DISTINCT basket_id) = 154998
         AND SUM(transaction_lines) = 1474048
         AND SUM(basket_value) = 4632938.00
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_shopping_baskets;

-- Compare basket spending across shopping periods

SELECT
    shopping_period,

    COUNT(*) AS total_baskets,

    COUNT(DISTINCT household_id)
        AS active_households,

    SUM(basket_value) AS total_sales,

    ROUND(AVG(basket_value), 2)
        AS average_basket_value,

    ROUND(AVG(unique_products), 2)
        AS average_products_per_basket,

    ROUND(AVG(unique_categories), 2)
        AS average_categories_per_basket,

    ROUND(
        100.0 * SUM(basket_value)
        / SUM(SUM(basket_value)) OVER (),
        2
    ) AS sales_contribution_pct,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (),
        2
    ) AS basket_contribution_pct,

    ROUND(
        SUM(basket_value)
        / COUNT(DISTINCT transaction_hour),
        2
    ) AS sales_per_hour_slot

FROM vw_shopping_baskets

GROUP BY shopping_period
ORDER BY shopping_period;

-- Identify peak sales hours and high-value shopping hours

WITH hourly_performance AS (

    SELECT
        transaction_hour,

        COUNT(*) AS total_baskets,

        SUM(basket_value) AS total_sales,

        AVG(basket_value) AS average_basket_value,

        AVG(unique_products)
            AS average_products_per_basket

    FROM vw_shopping_baskets

    GROUP BY transaction_hour
)

SELECT
    transaction_hour,
    total_baskets,
    total_sales,

    ROUND(average_basket_value, 2)
        AS average_basket_value,

    ROUND(average_products_per_basket, 2)
        AS average_products_per_basket,

    DENSE_RANK() OVER (
        ORDER BY total_sales DESC
    ) AS sales_rank,

    DENSE_RANK() OVER (
        ORDER BY total_baskets DESC
    ) AS basket_volume_rank,

    DENSE_RANK() OVER (
        ORDER BY average_basket_value DESC
    ) AS basket_value_rank

FROM hourly_performance

ORDER BY transaction_hour;

-- Compare shopping behaviour across relative weekdays

SELECT
    relative_day,

    COUNT(*) AS total_baskets,

    COUNT(DISTINCT household_id)
        AS active_households,

    SUM(basket_value) AS total_sales,

    ROUND(AVG(basket_value), 2)
        AS average_basket_value,

    ROUND(AVG(unique_products), 2)
        AS average_products_per_basket,

    ROUND(
        100.0 * SUM(basket_value)
        / SUM(SUM(basket_value)) OVER (),
        2
    ) AS sales_contribution_pct,

    DENSE_RANK() OVER (
        ORDER BY SUM(basket_value) DESC
    ) AS sales_rank

FROM vw_shopping_baskets

GROUP BY relative_day
ORDER BY relative_day;

-- Identify the highest-performing shopping time slots

SELECT
    relative_day,
    transaction_hour,

    COUNT(*) AS total_baskets,

    SUM(basket_value) AS total_sales,

    ROUND(AVG(basket_value), 2)
        AS average_basket_value,

    ROUND(
        SUM(basket_value) / 52.0,
        2
    ) AS average_sales_per_week,

    ROUND(
        COUNT(*) / 52.0,
        2
    ) AS average_baskets_per_week

FROM vw_shopping_baskets

GROUP BY
    relative_day,
    transaction_hour

ORDER BY total_sales DESC

LIMIT 15;

-- Shopping Pattern Analysis — Key Findings
--
-- Time-of-Day Performance
--
-- Shopping Period  |  Total Baskets  |  Sales Contribution  |  Average Basket Value
-- Overnight  |  3,113  |  1.45%  |  $21.51
-- Morning  |  27,350  |  16.24%  |  $27.51
-- Afternoon  |  44,368  |  31.45%  |  $32.84
-- Evening  |  56,027  |  37.04%  |  $30.63
-- Night  |  24,140  |  13.83%  |  $26.54
--
-- Peak Shopping Behaviour
--
-- - Afternoon and evening accounted for 68.49% of recorded sales.
-- - Evening recorded the highest sales and basket volume.
-- - Afternoon recorded the highest average basket value and average number of distinct
--   products per basket.
-- - The 17:00–17:59 interval generated $483,734.39 across 15,583 shopping baskets.
-- - The 13:00–13:59 interval recorded the highest average basket value of $33.95.
--
-- Relative Day Performance
--
-- - Relative day 7 generated $825,104.07 in recorded sales.
-- - Relative days 6 and 7 contributed 34.74% of total sales.
-- - Relative day 7 accounted for the six highest-performing day-hour combinations.
-- - Relative day 3 recorded the lowest sales contribution of 12.24%.
--
-- Business Interpretation
--
-- Peak shopping volume and peak basket spending occurred during different hours.
--
-- Afternoon shopping baskets contained more distinct products on average, while evening
-- shopping generated higher transaction volume.
--
-- These patterns provide a basis for investigating time-specific merchandising and
-- promotional opportunities.
--
-- Analytical Limitations
--
-- - Calendar dates and actual weekday names are unavailable.
-- - Results represent observed household panel activity.
-- - Shopping period lengths differ.
-- - Sales per hour slot represents cumulative sales across the reporting period for each
--   clock-hour equivalent.

-- 13. Executive Summary
--
-- Reporting Scope
--
-- - Reporting period — Weeks 50–101
-- - Reporting duration — 52 weeks
-- - Transaction lines — 1,474,048
-- - Shopping baskets — 154,998
-- - Active households — 2,477
-- - Recorded sales — $4,632,938.00
--
-- 13.1 Overall Sales Performance
--
-- Recorded sales increased by 2.56% between the two 26-week reporting periods, generating an
-- additional $58,538.88.
--
-- Average basket value increased by 5.75%, while shopping frequency declined by 3.69%.
--
-- Higher basket spending compensated for declining purchase frequency.
--
-- 13.2 Sales Growth Concentration
--
-- - Grocery contributed 50.41% of recorded sales.
-- - Five departments accounted for 84.23% of sales.
-- - Grocery and Drug GM generated combined sales growth of $94,928.40.
-- - The remaining departments collectively declined by $36,389.52.
--
-- 13.3 Product Concentration
--
-- - Approximately 16.22% of products with positive aggregate sales generated 80% of recorded
--   sales.
-- - The top 20% of eligible grocery products contributed 77.15% of grocery sales.
-- - Fuel products significantly influenced overall product rankings.
--
-- 13.4 Category Performance
--
-- - Gross category sales gains reached $197,961.77.
-- - Declining categories offset 70.43% of gross gains.
-- - Soup recorded the largest absolute sales increase.
-- - Kiosk gas coupon and miscellaneous sales recorded the largest absolute category decline.
-- - Soft drink sales declined by $9,626.10.
--
-- 13.5 Shopping Behaviour
--
-- - Afternoon and evening contributed 68.49% of sales.
-- - Peak sales and basket volume occurred between 17:00 and 17:59.
-- - Peak average basket spending occurred between 13:00 and 13:59.
--
-- 14. Business Recommendations
--
-- Priority  |  Business Area  |  Recommended Action
-- High  |  Customer Retention  |  Identify previously valuable households with declining purchase frequency.
-- High  |  Category Performance  |  Investigate categories experiencing declining household participation and spending.
-- High  |  Product Concentration  |  Review availability of high-contribution grocery products using inventory data where available.
-- Medium  |  Basket Growth  |  Identify complementary product categories for cross-selling opportunities.
-- Medium  |  Promotions  |  Evaluate promotional performance across customer segments and shopping periods.
-- Medium  |  Sales Monitoring  |  Monitor unusual weekly sales movements and investigate underlying category changes.
--
-- 15. Analytical Limitations
--
-- - Findings represent the observed household panel.
-- - Product cost and profitability information is unavailable.
-- - Calendar dates and geographical information are unavailable.
-- - Observed associations do not establish causal relationships.
-- - Period comparisons may be influenced by seasonality and changes in store coverage.
