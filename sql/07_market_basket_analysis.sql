-- Sales & Customer Analytics
-- 07. Market basket analysis | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Run after 04 in a single SQL session. The association threshold is 500 shared baskets.
-- Findings in comments refer to the original saved run.

-- Identify grocery categories frequently purchased together and evaluate potential
-- cross-selling and merchandising opportunities using support, confidence and lift.
--
-- Analytical Scope
--
-- - Reporting weeks 50–101
-- - Eligible grocery purchases
-- - Distinct category presence per basket
-- - Minimum 500 shared baskets for association analysis

-- Configure analytical environment

USE CATALOG workspace;

USE SCHEMA retail_analytics;

-- Create distinct basket-category combinations

CREATE OR REPLACE TEMP VIEW vw_grocery_basket_categories AS

SELECT DISTINCT
    basket_id,
    category

FROM vw_sales_enriched

WHERE week_number BETWEEN 50 AND 101
    AND grocery_purchase_flag = 1
    AND category IS NOT NULL;

-- Validate grocery basket composition

WITH basket_summary AS (

    SELECT
        basket_id,
        COUNT(*) AS category_count

    FROM vw_grocery_basket_categories

    GROUP BY basket_id
)

SELECT
    COUNT(*) AS total_grocery_baskets,

    COUNT_IF(category_count = 1)
        AS single_category_baskets,

    COUNT_IF(category_count >= 2)
        AS multiple_category_baskets,

    ROUND(AVG(category_count), 2)
        AS average_categories_per_basket,

    MEDIAN(category_count)
        AS median_categories_per_basket,

    MAX(category_count)
        AS maximum_categories_per_basket,

    (
        SELECT COUNT(DISTINCT category)
        FROM vw_grocery_basket_categories
    ) AS unique_categories

FROM basket_summary;

-- Calculate individual category basket frequency

CREATE OR REPLACE TEMP VIEW vw_category_frequency AS

SELECT
    category,

    COUNT(*) AS category_baskets

FROM vw_grocery_basket_categories

GROUP BY category;

-- Generate unique category pairs within each basket

CREATE OR REPLACE TEMP VIEW vw_category_pairs AS

SELECT
    a.category AS category_a,
    b.category AS category_b,

    COUNT(*) AS shared_baskets

FROM vw_grocery_basket_categories a

INNER JOIN vw_grocery_basket_categories b
    ON a.basket_id = b.basket_id
    AND a.category < b.category

GROUP BY
    a.category,
    b.category;

-- Calculate support, directional confidence and lift

CREATE OR REPLACE TEMP VIEW vw_market_basket_metrics AS

WITH basket_population AS (

    SELECT
        COUNT(DISTINCT basket_id) AS total_baskets

    FROM vw_grocery_basket_categories
)

SELECT
    p.category_a,
    p.category_b,

    a.category_baskets AS category_a_baskets,
    b.category_baskets AS category_b_baskets,

    p.shared_baskets,

    100.0 * p.shared_baskets
        / t.total_baskets AS support_pct,

    100.0 * p.shared_baskets
        / a.category_baskets AS confidence_a_to_b_pct,

    100.0 * p.shared_baskets
        / b.category_baskets AS confidence_b_to_a_pct,

    1.0 * p.shared_baskets * t.total_baskets
        / (a.category_baskets * b.category_baskets)
        AS lift

FROM vw_category_pairs p

INNER JOIN vw_category_frequency a
    ON p.category_a = a.category

INNER JOIN vw_category_frequency b
    ON p.category_b = b.category

CROSS JOIN basket_population t;

-- Validate association metrics and category pair coverage

SELECT
    COUNT(*) AS observed_category_pairs,

    COUNT_IF(shared_baskets >= 500)
        AS eligible_category_pairs,

    COUNT_IF(shared_baskets >= 500 AND lift > 1)
        AS positive_associations,

    COUNT_IF(shared_baskets >= 500 AND lift < 1)
        AS negative_associations,

    MAX(shared_baskets)
        AS maximum_shared_baskets,

    ROUND(MAX(support_pct), 2)
        AS maximum_support_pct,

    ROUND(
        MAX(CASE
            WHEN shared_baskets >= 500 THEN lift
        END), 2
    ) AS maximum_eligible_lift,

    COUNT_IF(
        support_pct NOT BETWEEN 0 AND 100
        OR confidence_a_to_b_pct NOT BETWEEN 0 AND 100
        OR confidence_b_to_a_pct NOT BETWEEN 0 AND 100
        OR lift <= 0
        OR lift IS NULL
        OR shared_baskets > category_a_baskets
        OR shared_baskets > category_b_baskets
    ) AS invalid_records

FROM vw_market_basket_metrics;

-- Identify the most frequently purchased category pairs

SELECT
    category_a,
    category_b,
    shared_baskets,

    ROUND(support_pct, 2)
        AS support_pct,

    ROUND(confidence_a_to_b_pct, 2)
        AS confidence_a_to_b_pct,

    ROUND(confidence_b_to_a_pct, 2)
        AS confidence_b_to_a_pct,

    ROUND(lift, 2)
        AS lift_value

FROM vw_market_basket_metrics

WHERE shared_baskets >= 500

ORDER BY shared_baskets DESC

LIMIT 15;

-- Identify strongest positive category associations

SELECT
    category_a,
    category_b,
    shared_baskets,

    ROUND(support_pct, 2)
        AS support_pct,

    ROUND(confidence_a_to_b_pct, 2)
        AS confidence_a_to_b_pct,

    ROUND(confidence_b_to_a_pct, 2)
        AS confidence_b_to_a_pct,

    ROUND(lift, 2)
        AS lift_value

FROM vw_market_basket_metrics

WHERE shared_baskets >= 500
    AND lift > 1

ORDER BY lift DESC, shared_baskets DESC

LIMIT 15;

-- Key Findings and Recommendations
--
-- - Analysed 120,351 eligible grocery baskets across 93 product categories.
-- - Identified 4,223 observed category combinations, including 1,812 with at least 500
--   shared baskets.
-- - Bread and milk recorded the highest purchase volume with 17,751 shared baskets.
-- - Cat food and cat litter recorded the strongest eligible association with a lift of
--   13.60.
-- - Dry pasta and pasta sauce appeared together in 3,571 baskets with a lift of 8.34.
--
-- Business Recommendations
--
-- - Prioritise pasta and sauce for cross-selling experiments.
-- - Evaluate complementary household cleaning products for targeted promotional campaigns.
-- - Test merchandising recommendations using control groups before wider implementation.
--
-- Limitations
--
-- Association metrics describe observed purchasing patterns. Basket size, category
-- popularity and household purchasing behaviour may influence results.
--
-- Incremental sales from promotional interventions have not been established.
