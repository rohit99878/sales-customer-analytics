-- Sales & Customer Analytics
-- 08. Campaign and promotion analysis | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Run after 04 in a single SQL session. Campaign and promotion measures use different keys.
-- Findings in comments refer to the original saved run.

-- Evaluate promotional data coverage, campaign participation, coupon redemption and
-- purchasing behaviour to identify marketing optimisation opportunities.
--
-- Unmatched promotional records are treated as unknown promotion coverage.
--
-- Observed purchasing differences are interpreted as associations unless causal evidence is
-- available.

-- Configure analytical environment

USE CATALOG workspace;

USE SCHEMA retail_analytics;

-- Evaluate promotion coverage within the reporting period

SELECT
    COUNT(*) AS total_transaction_lines,

    COUNT(DISTINCT store_id) AS total_stores,

    COUNT(DISTINCT week_number) AS total_weeks,

    COUNT_IF(promotion_matched_flag = 1)
        AS matched_transaction_lines,

    COUNT_IF(promotion_matched_flag = 0)
        AS unmatched_transaction_lines,

    ROUND(
        100.0 * COUNT_IF(promotion_matched_flag = 1)
        / COUNT(*),
        2
    ) AS transaction_match_pct,

    COUNT(DISTINCT CASE
        WHEN promotion_matched_flag = 1
        THEN store_id
    END) AS stores_with_matched_promotions,

    COUNT(DISTINCT CASE
        WHEN promotion_matched_flag = 1
        THEN week_number
    END) AS weeks_with_matched_promotions,

    SUM(sales_value) AS total_sales,

    SUM(CASE
        WHEN promotion_matched_flag = 1
        THEN sales_value ELSE 0
    END) AS matched_sales

FROM vw_sales_enriched

WHERE week_number BETWEEN 50 AND 101;

-- Establish observed promotional store-week coverage

CREATE OR REPLACE TEMP VIEW vw_promotion_coverage AS

SELECT DISTINCT
    store_id,
    week_number

FROM vw_promotions_aggregated

WHERE week_number BETWEEN 50 AND 101;

-- Distinguish promotion matches from coverage gaps

WITH coverage_classification AS (

    SELECT
        s.basket_id,
        s.store_id,
        s.household_id,
        s.sales_value,

        CASE
            WHEN s.promotion_matched_flag = 1
                THEN 'Matched Promotion'

            WHEN p.store_id IS NOT NULL
                THEN 'Unmatched Within Observed Store-Week'

            ELSE 'No Observed Store-Week Coverage'
        END AS coverage_status

    FROM vw_sales_enriched s

    LEFT JOIN vw_promotion_coverage p
        ON s.store_id = p.store_id
        AND s.week_number = p.week_number

    WHERE s.week_number BETWEEN 50 AND 101
)

SELECT
    coverage_status,

    COUNT(*) AS transaction_lines,

    COUNT(DISTINCT basket_id) AS baskets,

    COUNT(DISTINCT household_id) AS households,

    COUNT(DISTINCT store_id) AS stores,

    SUM(sales_value) AS total_sales,

    ROUND(
        100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER (),
        2
    ) AS transaction_contribution_pct,

    ROUND(
        100.0 * SUM(sales_value)
        / SUM(SUM(sales_value)) OVER (),
        2
    ) AS sales_contribution_pct

FROM coverage_classification

GROUP BY coverage_status

ORDER BY transaction_lines DESC;

-- Compare recorded promotion types

SELECT
    promotion_type,

    COUNT(*) AS transaction_lines,

    COUNT(DISTINCT basket_id) AS baskets,

    COUNT(DISTINCT household_id) AS households,

    COUNT(DISTINCT product_id) AS unique_products,

    SUM(sales_value) AS total_sales,

    ROUND(AVG(sales_value), 2)
        AS average_line_sales,

    ROUND(
        100.0 * SUM(sales_value)
        / SUM(SUM(sales_value)) OVER (),
        2
    ) AS matched_sales_contribution_pct,

    ROUND(
        100.0 * COUNT_IF(retail_discount_flag = 1)
        / COUNT(*),
        2
    ) AS discounted_line_pct

FROM vw_sales_enriched

WHERE week_number BETWEEN 50 AND 101
    AND promotion_matched_flag = 1

GROUP BY promotion_type

ORDER BY total_sales DESC;

-- Identify campaigns fully contained within
-- the selected reporting period

CREATE OR REPLACE TEMP VIEW vw_reporting_campaigns AS

SELECT
    campaign_id,
    campaign_type,
    start_day,
    end_day,
    campaign_duration

FROM vw_campaigns_clean

WHERE campaign_eligible_flag = 1
    AND start_day >= 342
    AND end_day <= 705;

-- Evaluate campaign coverage and household participation

SELECT
    c.campaign_type,

    COUNT(DISTINCT c.campaign_id)
        AS total_campaigns,

    COUNT(a.household_id)
        AS total_assignments,

    COUNT(DISTINCT a.household_id)
        AS unique_households,

    MIN(c.start_day) AS earliest_start_day,

    MAX(c.end_day) AS latest_end_day

FROM vw_reporting_campaigns c

LEFT JOIN campaign_assignments a
    ON c.campaign_id = a.campaign_id

GROUP BY c.campaign_type

ORDER BY total_assignments DESC;

-- Create household-campaign redemption dataset

CREATE OR REPLACE TEMP VIEW vw_campaign_redemption AS

WITH redemption_summary AS (

    SELECT
        r.campaign_id,
        r.household_id,

        COUNT(*) AS redemption_count,

        COUNT(DISTINCT r.coupon_upc)
            AS distinct_coupons_redeemed,

        MIN(r.redemption_day)
            AS first_redemption_day

    FROM coupon_redemptions r

    INNER JOIN vw_reporting_campaigns c
        ON r.campaign_id = c.campaign_id
        AND r.redemption_day BETWEEN
            c.start_day AND c.end_day

    GROUP BY
        r.campaign_id,
        r.household_id
)

SELECT
    a.household_id,
    c.campaign_id,
    c.campaign_type,
    c.start_day,
    c.end_day,
    c.campaign_duration,

    COALESCE(r.redemption_count, 0)
        AS redemption_count,

    COALESCE(r.distinct_coupons_redeemed, 0)
        AS distinct_coupons_redeemed,

    r.first_redemption_day,

    r.first_redemption_day - c.start_day
        AS days_to_first_redemption,

    CASE
        WHEN r.household_id IS NOT NULL THEN 1
        ELSE 0
    END AS redemption_flag

FROM campaign_assignments a

INNER JOIN vw_reporting_campaigns c
    ON a.campaign_id = c.campaign_id

LEFT JOIN redemption_summary r
    ON a.campaign_id = r.campaign_id
    AND a.household_id = r.household_id;

-- Validate campaign redemption dataset

SELECT
    COUNT(*) AS total_assignments,

    COUNT(DISTINCT household_id, campaign_id)
        AS unique_assignments,

    COUNT(*) - COUNT(
        DISTINCT household_id, campaign_id
    ) AS duplicate_assignments,

    COUNT(DISTINCT household_id)
        AS participating_households,

    COUNT(DISTINCT campaign_id)
        AS total_campaigns,

    SUM(redemption_flag)
        AS redeemed_assignments,

    SUM(redemption_count)
        AS total_redemptions,

    COUNT_IF(
        days_to_first_redemption < 0
        OR days_to_first_redemption >= campaign_duration
    ) AS invalid_redemption_windows

FROM vw_campaign_redemption;

-- Compare campaign redemption performance by type

SELECT
    campaign_type,

    COUNT(DISTINCT campaign_id)
        AS campaigns,

    COUNT(*) AS total_assignments,

    SUM(redemption_flag)
        AS redeemed_assignments,

    SUM(redemption_count)
        AS total_redemptions,

    ROUND(
        100.0 * SUM(redemption_flag)
        / COUNT(*),
        2
    ) AS assignment_redemption_rate_pct,

    ROUND(
        SUM(redemption_count)
        / NULLIF(SUM(redemption_flag), 0),
        2
    ) AS redemptions_per_redeemed_assignment,

    ROUND(AVG(days_to_first_redemption), 2)
        AS average_days_to_redeem,

    MEDIAN(days_to_first_redemption)
        AS median_days_to_redeem

FROM vw_campaign_redemption

GROUP BY campaign_type

ORDER BY assignment_redemption_rate_pct DESC;

-- Evaluate individual campaign performance

SELECT
    campaign_id,
    campaign_type,
    campaign_duration,

    COUNT(*) AS total_assignments,

    SUM(redemption_flag) AS redeemed_assignments,

    SUM(redemption_count) AS total_redemptions,

    ROUND(
        100.0 * SUM(redemption_flag)
        / COUNT(*),
        2
    ) AS redemption_rate_pct,

    ROUND(AVG(days_to_first_redemption), 2)
        AS average_days_to_redeem,

    DENSE_RANK() OVER (
        PARTITION BY campaign_type
        ORDER BY AVG(redemption_flag) DESC
    ) AS campaign_rank_within_type

FROM vw_campaign_redemption

GROUP BY
    campaign_id,
    campaign_type,
    campaign_duration

ORDER BY
    campaign_type,
    campaign_rank_within_type;

-- Compare household purchasing activity before
-- and during campaigns using equal observation windows

CREATE OR REPLACE TEMP VIEW vw_campaign_spending AS

WITH daily_purchases AS (

    SELECT
        household_id,
        transaction_day,

        SUM(sales_value) AS daily_sales,

        COUNT(DISTINCT basket_id) AS daily_baskets

    FROM vw_sales_enriched

    WHERE positive_purchase_flag = 1
        AND transaction_day <= 705

    GROUP BY
        household_id,
        transaction_day
)

SELECT
    c.household_id,
    c.campaign_id,
    c.campaign_type,
    c.campaign_duration,
    c.redemption_flag,

    SUM(
        CASE
            WHEN t.transaction_day < c.start_day
            THEN t.daily_sales
            ELSE 0
        END
    ) AS before_sales,

    SUM(
        CASE
            WHEN t.transaction_day >= c.start_day
            THEN t.daily_sales
            ELSE 0
        END
    ) AS during_sales,

    SUM(
        CASE
            WHEN t.transaction_day < c.start_day
            THEN t.daily_baskets
            ELSE 0
        END
    ) AS before_baskets,

    SUM(
        CASE
            WHEN t.transaction_day >= c.start_day
            THEN t.daily_baskets
            ELSE 0
        END
    ) AS during_baskets

FROM vw_campaign_redemption c

LEFT JOIN daily_purchases t
    ON c.household_id = t.household_id
    AND t.transaction_day BETWEEN
        c.start_day - c.campaign_duration
        AND c.end_day

WHERE c.start_day - c.campaign_duration >= 1

GROUP BY
    c.household_id,
    c.campaign_id,
    c.campaign_type,
    c.campaign_duration,
    c.redemption_flag;

-- Validate campaign spending comparison

SELECT
    COUNT(*) AS total_assignments,

    COUNT(DISTINCT household_id, campaign_id)
        AS unique_assignments,

    COUNT(DISTINCT campaign_id)
        AS total_campaigns,

    COUNT(DISTINCT household_id)
        AS total_households,

    COUNT_IF(before_sales = 0)
        AS no_previous_spending,

    COUNT_IF(during_sales = 0)
        AS no_campaign_spending,

    COUNT_IF(before_sales IS NULL
        OR during_sales IS NULL)
        AS missing_spending_records,

    CASE
        WHEN COUNT(*) = 6251
         AND COUNT(DISTINCT household_id, campaign_id) = 6251
         AND COUNT(DISTINCT campaign_id) = 23
         AND SUM(redemption_flag) = 798
        THEN 'PASS'
        ELSE 'REVIEW'
    END AS validation_status

FROM vw_campaign_spending;

-- Compare purchasing behaviour by campaign type
-- and redemption participation

SELECT
    campaign_type,

    CASE
        WHEN redemption_flag = 1 THEN 'Redeemed'
        ELSE 'Not Redeemed'
    END AS redemption_status,

    COUNT(*) AS assignments,

    ROUND(AVG(before_sales), 2)
        AS average_before_sales,

    ROUND(AVG(during_sales), 2)
        AS average_during_sales,

    ROUND(AVG(during_sales - before_sales), 2)
        AS average_sales_change,

    ROUND(
        100.0 * (SUM(during_sales) - SUM(before_sales))
        / NULLIF(SUM(before_sales), 0),
        2
    ) AS sales_change_pct,

    ROUND(AVG(before_baskets), 2)
        AS average_before_baskets,

    ROUND(AVG(during_baskets), 2)
        AS average_during_baskets,

    ROUND(
        100.0 * (SUM(during_baskets) - SUM(before_baskets))
        / NULLIF(SUM(before_baskets), 0),
        2
    ) AS basket_change_pct

FROM vw_campaign_spending

GROUP BY
    campaign_type,
    redemption_flag

ORDER BY
    campaign_type,
    redemption_flag DESC;

-- Key Findings and Recommendations
--
-- Promotional Coverage
--
-- - Promotional records matched 22.41% of transaction lines.
-- - Mailer-only promotions contributed 54.89% of matched sales.
-- - Unmatched transactions were retained as having unknown promotional status.
--
-- Campaign Performance
--
-- - Analysed 23 campaigns covering 6,251 household-campaign assignments and 1,517 distinct
--   households.
-- - Overall assignment redemption reached 12.77%.
-- - Type A recorded the highest redemption rate at 17.29%.
-- - Campaign 18 achieved an 18.89% redemption rate across 1,133 assignments.
--
-- Purchasing Behaviour
--
-- Average spending among redeeming assignments increased during campaigns by 9.05% for Type
-- A, 3.91% for Type B and 12.66% for Type C.
--
-- Redeeming households also exhibited higher baseline spending across all three campaign
-- types.
--
-- Recommendations
--
-- - Investigate targeting and offer characteristics associated with higher redemption rates.
-- - Evaluate campaign performance against baseline household purchasing behaviour.
-- - Use controlled experiments to estimate incremental promotional revenue.
--
-- Limitations
--
-- Campaign participation, overlapping campaign windows, selection bias and differences in
-- campaign duration limit causal interpretation.
