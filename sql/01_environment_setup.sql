-- Sales & Customer Analytics
-- 01. Environment setup | Databricks SQL
-- Author: Rohit Mendhekar
-- Dataset: dunnhumby - The Complete Journey
--
-- Prepare the project schema and raw file volume before loading Delta tables.
-- On the first run, execute sections 1 and 2, upload the files, then run 3 and 4.

-- 1. Select the project schema
-- Check that the workspace catalog is available and confirm the active schema.

SHOW CATALOGS;

CREATE SCHEMA IF NOT EXISTS workspace.retail_analytics;

SHOW SCHEMAS IN workspace;

USE CATALOG workspace;
USE SCHEMA retail_analytics;

SELECT
    CURRENT_CATALOG() AS catalog_name,
    CURRENT_SCHEMA() AS schema_name;

-- 2. Prepare the managed volume
-- Existing schemas and volumes are preserved when this script is rerun.

CREATE VOLUME IF NOT EXISTS workspace.retail_analytics.raw_data;

SHOW VOLUMES IN workspace.retail_analytics;

DESCRIBE VOLUME workspace.retail_analytics.raw_data;

-- 3. Upload and verify the source files
-- Before continuing, upload these eight CSV files directly to
-- /Volumes/workspace/retail_analytics/raw_data/
--
--   transaction_data.csv     product.csv
--   hh_demographic.csv       causal_data.csv
--   campaign_desc.csv        campaign_table.csv
--   coupon.csv               coupon_redempt.csv
--
-- Compare the listing with the filenames above before running the previews.

LIST '/Volumes/workspace/retail_analytics/raw_data/';

-- 4. Inspect transaction_data.csv
-- Check the parsed headers and sample rows before applying types in script 02.

SELECT *
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/transaction_data.csv',
    format => 'csv',
    header => true,
    inferSchema => false
)
LIMIT 10;

-- Count rows with rescued data. Investigate any nonzero count before loading.
-- This check covers transaction_data.csv only.

SELECT
    COUNT(*) AS total_records,
    COUNT(_rescued_data) AS rescued_records
FROM READ_FILES(
    '/Volumes/workspace/retail_analytics/raw_data/transaction_data.csv',
    format => 'csv',
    header => true,
    inferSchema => false
);
