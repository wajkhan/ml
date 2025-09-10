-- =====================================================
-- Phase 1: Data Foundation - Data Access Setup
-- Snowflake Warehouse Credit Usage Forecasting Model
-- =====================================================

-- This script sets up the initial data access and exploration
-- for the warehouse credit usage forecasting model

-- =====================================================
-- 1. ROLE AND PERMISSION SETUP
-- =====================================================

-- Create dedicated role for the ML project
USE ROLE ACCOUNTADMIN;

CREATE ROLE IF NOT EXISTS ML_WAREHOUSE_FORECAST_ROLE;
GRANT USAGE ON WAREHOUSE COMPUTE_WH TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT USAGE ON DATABASE SNOWFLAKE TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT USAGE ON SCHEMA SNOWFLAKE.ACCOUNT_USAGE TO ROLE ML_WAREHOUSE_FORECAST_ROLE;

-- Grant necessary permissions for data access
GRANT SELECT ON ALL TABLES IN SCHEMA SNOWFLAKE.ACCOUNT_USAGE TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT SELECT ON ALL VIEWS IN SCHEMA SNOWFLAKE.ACCOUNT_USAGE TO ROLE ML_WAREHOUSE_FORECAST_ROLE;

-- Grant permissions for creating objects in our project database
GRANT CREATE DATABASE ON ACCOUNT TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT CREATE SCHEMA ON ACCOUNT TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT CREATE TABLE ON ACCOUNT TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT CREATE VIEW ON ACCOUNT TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT CREATE FUNCTION ON ACCOUNT TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT CREATE PROCEDURE ON ACCOUNT TO ROLE ML_WAREHOUSE_FORECAST_ROLE;

-- =====================================================
-- 2. PROJECT DATABASE AND SCHEMA SETUP
-- =====================================================

-- Create project database
CREATE DATABASE IF NOT EXISTS WAREHOUSE_FORECAST_DB;
USE DATABASE WAREHOUSE_FORECAST_DB;

-- Create schemas for different data layers
CREATE SCHEMA IF NOT EXISTS RAW_DATA;
CREATE SCHEMA IF NOT EXISTS FEATURES;
CREATE SCHEMA IF NOT EXISTS MODELS;
CREATE SCHEMA IF NOT EXISTS PREDICTIONS;
CREATE SCHEMA IF NOT EXISTS MONITORING;

-- Grant permissions to the ML role
GRANT USAGE ON DATABASE WAREHOUSE_FORECAST_DB TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT USAGE ON ALL SCHEMAS IN DATABASE WAREHOUSE_FORECAST_DB TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT CREATE TABLE ON ALL SCHEMAS IN DATABASE WAREHOUSE_FORECAST_DB TO ROLE ML_WAREHOUSE_FORECAST_ROLE;
GRANT CREATE VIEW ON ALL SCHEMAS IN DATABASE WAREHOUSE_FORECAST_DB TO ROLE ML_WAREHOUSE_FORECAST_ROLE;

-- =====================================================
-- 3. DATA RETENTION AND STORAGE SETTINGS
-- =====================================================

-- Set up data retention policies
ALTER DATABASE WAREHOUSE_FORECAST_DB SET DATA_RETENTION_TIME_IN_DAYS = 730; -- 2 years retention

-- Create file formats for data import/export
CREATE OR REPLACE FILE FORMAT CSV_FORMAT
    TYPE = 'CSV'
    FIELD_DELIMITER = ','
    RECORD_DELIMITER = '\n'
    SKIP_HEADER = 1
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    TRIM_SPACE = TRUE
    ERROR_ON_COLUMN_COUNT_MISMATCH = FALSE
    ESCAPE = 'NONE'
    ESCAPE_UNENCLOSED_FIELD = '\134'
    DATE_FORMAT = 'AUTO'
    TIMESTAMP_FORMAT = 'AUTO'
    NULL_IF = ('NULL', 'null', 'NULL', 'null', '');

-- =====================================================
-- 4. INITIAL DATA EXPLORATION QUERIES
-- =====================================================

-- Switch to the ML role for data exploration
USE ROLE ML_WAREHOUSE_FORECAST_ROLE;
USE DATABASE WAREHOUSE_FORECAST_DB;
USE SCHEMA RAW_DATA;

-- =====================================================
-- 5. DATA AVAILABILITY CHECK
-- =====================================================

-- Check data availability in Account Usage schema
CREATE OR REPLACE VIEW data_availability_check AS
SELECT 
    'WAREHOUSE_METERING_HISTORY' as table_name,
    COUNT(*) as record_count,
    MIN(start_time) as earliest_date,
    MAX(start_time) as latest_date,
    COUNT(DISTINCT warehouse_name) as unique_warehouses
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'QUERY_HISTORY' as table_name,
    COUNT(*) as record_count,
    MIN(start_time) as earliest_date,
    MAX(start_time) as latest_date,
    COUNT(DISTINCT warehouse_name) as unique_warehouses
FROM snowflake.account_usage.query_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'WAREHOUSE_LOAD_HISTORY' as table_name,
    COUNT(*) as record_count,
    MIN(start_time) as earliest_date,
    MAX(start_time) as latest_date,
    COUNT(DISTINCT warehouse_name) as unique_warehouses
FROM snowflake.account_usage.warehouse_load_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'WAREHOUSE_EVENTS_HISTORY' as table_name,
    COUNT(*) as record_count,
    MIN(event_timestamp) as earliest_date,
    MAX(event_timestamp) as latest_date,
    COUNT(DISTINCT warehouse_name) as unique_warehouses
FROM snowflake.account_usage.warehouse_events_history
WHERE event_timestamp >= DATEADD('day', -30, CURRENT_DATE());

-- =====================================================
-- 6. WAREHOUSE INVENTORY
-- =====================================================

-- Create view for warehouse inventory and configuration
CREATE OR REPLACE VIEW warehouse_inventory AS
SELECT 
    warehouse_name,
    warehouse_size,
    auto_suspend,
    auto_resume,
    min_cluster_count,
    max_cluster_count,
    scaling_policy,
    created_on,
    resumed_on,
    owner
FROM snowflake.account_usage.warehouses
WHERE deleted IS NULL
ORDER BY warehouse_name;

-- =====================================================
-- 7. DATA QUALITY INITIAL ASSESSMENT
-- =====================================================

-- Create view for initial data quality assessment
CREATE OR REPLACE VIEW data_quality_assessment AS
SELECT 
    'warehouse_metering_history' as source_table,
    COUNT(*) as total_records,
    COUNT(DISTINCT warehouse_name) as unique_warehouses,
    COUNT(CASE WHEN credits_used IS NULL THEN 1 END) as null_credits,
    COUNT(CASE WHEN credits_used < 0 THEN 1 END) as negative_credits,
    AVG(credits_used) as avg_credits,
    STDDEV(credits_used) as stddev_credits,
    MIN(credits_used) as min_credits,
    MAX(credits_used) as max_credits
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -7, CURRENT_DATE())

UNION ALL

SELECT 
    'query_history' as source_table,
    COUNT(*) as total_records,
    COUNT(DISTINCT warehouse_name) as unique_warehouses,
    COUNT(CASE WHEN execution_time IS NULL THEN 1 END) as null_execution_time,
    COUNT(CASE WHEN execution_time < 0 THEN 1 END) as negative_execution_time,
    AVG(execution_time) as avg_execution_time,
    STDDEV(execution_time) as stddev_execution_time,
    MIN(execution_time) as min_execution_time,
    MAX(execution_time) as max_execution_time
FROM snowflake.account_usage.query_history
WHERE start_time >= DATEADD('day', -7, CURRENT_DATE());

-- =====================================================
-- 8. INITIAL DATA EXTRACTION PROCEDURE
-- =====================================================

-- Create procedure for initial data extraction
CREATE OR REPLACE PROCEDURE extract_initial_data()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    result STRING;
BEGIN
    -- Extract warehouse metering data for the last 2 years
    CREATE OR REPLACE TABLE warehouse_metering_raw AS
    SELECT 
        warehouse_name,
        start_time,
        end_time,
        credits_used,
        credits_used_compute,
        credits_used_cloud_services,
        CURRENT_TIMESTAMP() as extracted_at
    FROM snowflake.account_usage.warehouse_metering_history
    WHERE start_time >= DATEADD('year', -2, CURRENT_DATE())
    ORDER BY warehouse_name, start_time;
    
    -- Extract query history data for the last 2 years
    CREATE OR REPLACE TABLE query_history_raw AS
    SELECT 
        query_id,
        warehouse_name,
        start_time,
        end_time,
        execution_time,
        total_elapsed_time,
        rows_produced,
        bytes_scanned,
        query_type,
        warehouse_size,
        CURRENT_TIMESTAMP() as extracted_at
    FROM snowflake.account_usage.query_history
    WHERE start_time >= DATEADD('year', -2, CURRENT_DATE())
    ORDER BY warehouse_name, start_time;
    
    -- Extract warehouse load history for the last 2 years
    CREATE OR REPLACE TABLE warehouse_load_raw AS
    SELECT 
        warehouse_name,
        start_time,
        end_time,
        avg_running,
        avg_queued_load,
        avg_queued_provisioning,
        avg_blocked,
        CURRENT_TIMESTAMP() as extracted_at
    FROM snowflake.account_usage.warehouse_load_history
    WHERE start_time >= DATEADD('year', -2, CURRENT_DATE())
    ORDER BY warehouse_name, start_time;
    
    -- Extract warehouse events for the last 2 years
    CREATE OR REPLACE TABLE warehouse_events_raw AS
    SELECT 
        warehouse_name,
        event_name,
        event_timestamp,
        warehouse_size,
        CURRENT_TIMESTAMP() as extracted_at
    FROM snowflake.account_usage.warehouse_events_history
    WHERE event_timestamp >= DATEADD('year', -2, CURRENT_DATE())
    ORDER BY warehouse_name, event_timestamp;
    
    result := 'Initial data extraction completed successfully. ' ||
              'Extracted data for the last 2 years from Account Usage schema.';
    
    RETURN result;
END;
$$;

-- =====================================================
-- 9. DATA VALIDATION PROCEDURE
-- =====================================================

-- Create procedure for data validation
CREATE OR REPLACE PROCEDURE validate_extracted_data()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    validation_results STRING;
    metering_count INTEGER;
    query_count INTEGER;
    load_count INTEGER;
    events_count INTEGER;
BEGIN
    -- Count records in each extracted table
    SELECT COUNT(*) INTO metering_count FROM warehouse_metering_raw;
    SELECT COUNT(*) INTO query_count FROM query_history_raw;
    SELECT COUNT(*) INTO load_count FROM warehouse_load_raw;
    SELECT COUNT(*) INTO events_count FROM warehouse_events_raw;
    
    -- Check for data quality issues
    validation_results := 'Data Validation Results:' || CHAR(10) ||
                         'Warehouse Metering Records: ' || metering_count || CHAR(10) ||
                         'Query History Records: ' || query_count || CHAR(10) ||
                         'Warehouse Load Records: ' || load_count || CHAR(10) ||
                         'Warehouse Events Records: ' || events_count || CHAR(10) ||
                         'Validation completed at: ' || CURRENT_TIMESTAMP();
    
    RETURN validation_results;
END;
$$;

-- =====================================================
-- 10. EXECUTION INSTRUCTIONS
-- =====================================================

-- To execute this setup:
-- 1. Run the role and permission setup (lines 1-25)
-- 2. Run the database and schema setup (lines 27-45)
-- 3. Run the data retention and storage settings (lines 47-65)
-- 4. Run the data exploration queries (lines 67-120)
-- 5. Execute the initial data extraction: CALL extract_initial_data();
-- 6. Validate the extracted data: CALL validate_extracted_data();

-- =====================================================
-- END OF DATA ACCESS SETUP
-- =====================================================
