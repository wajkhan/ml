-- =====================================================
-- Phase 1: Data Foundation - Data Exploration
-- Snowflake Warehouse Credit Usage Forecasting Model
-- =====================================================

-- This script provides comprehensive data exploration queries
-- to understand the warehouse usage patterns and data quality

-- =====================================================
-- 1. WAREHOUSE USAGE OVERVIEW
-- =====================================================

-- Overall warehouse usage summary for the last 30 days
CREATE OR REPLACE VIEW warehouse_usage_summary AS
SELECT 
    warehouse_name,
    COUNT(*) as usage_days,
    SUM(credits_used) as total_credits,
    AVG(credits_used) as avg_daily_credits,
    MAX(credits_used) as max_daily_credits,
    MIN(credits_used) as min_daily_credits,
    STDDEV(credits_used) as credits_stddev,
    -- Calculate coefficient of variation (CV) to measure variability
    CASE 
        WHEN AVG(credits_used) > 0 THEN STDDEV(credits_used) / AVG(credits_used)
        ELSE 0 
    END as credits_cv,
    -- Calculate usage frequency
    COUNT(*) / 30.0 as usage_frequency
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())
GROUP BY warehouse_name
ORDER BY total_credits DESC;

-- =====================================================
-- 2. TEMPORAL PATTERNS ANALYSIS
-- =====================================================

-- Daily usage patterns
CREATE OR REPLACE VIEW daily_usage_patterns AS
SELECT 
    DATE(start_time) as usage_date,
    DAYOFWEEK(start_time) as day_of_week,
    DAYNAME(start_time) as day_name,
    COUNT(DISTINCT warehouse_name) as active_warehouses,
    SUM(credits_used) as total_credits,
    AVG(credits_used) as avg_credits,
    COUNT(*) as total_usage_records
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -90, CURRENT_DATE())
GROUP BY DATE(start_time), DAYOFWEEK(start_time), DAYNAME(start_time)
ORDER BY usage_date DESC;

-- Hourly usage patterns
CREATE OR REPLACE VIEW hourly_usage_patterns AS
SELECT 
    HOUR(start_time) as usage_hour,
    COUNT(DISTINCT warehouse_name) as active_warehouses,
    SUM(credits_used) as total_credits,
    AVG(credits_used) as avg_credits,
    COUNT(*) as total_usage_records
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())
GROUP BY HOUR(start_time)
ORDER BY usage_hour;

-- Monthly usage trends
CREATE OR REPLACE VIEW monthly_usage_trends AS
SELECT 
    YEAR(start_time) as usage_year,
    MONTH(start_time) as usage_month,
    COUNT(DISTINCT warehouse_name) as active_warehouses,
    SUM(credits_used) as total_credits,
    AVG(credits_used) as avg_credits,
    COUNT(*) as total_usage_records
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('year', -2, CURRENT_DATE())
GROUP BY YEAR(start_time), MONTH(start_time)
ORDER BY usage_year DESC, usage_month DESC;

-- =====================================================
-- 3. WAREHOUSE SIZE AND PERFORMANCE ANALYSIS
-- =====================================================

-- Warehouse size distribution and performance
CREATE OR REPLACE VIEW warehouse_size_analysis AS
SELECT 
    warehouse_size,
    COUNT(DISTINCT warehouse_name) as warehouse_count,
    SUM(credits_used) as total_credits,
    AVG(credits_used) as avg_credits,
    AVG(execution_time) as avg_execution_time,
    AVG(total_elapsed_time) as avg_total_time,
    COUNT(*) as total_queries
FROM snowflake.account_usage.query_history qh
JOIN snowflake.account_usage.warehouse_metering_history wmh
    ON qh.warehouse_name = wmh.warehouse_name
    AND DATE(qh.start_time) = DATE(wmh.start_time)
WHERE qh.start_time >= DATEADD('day', -30, CURRENT_DATE())
GROUP BY warehouse_size
ORDER BY total_credits DESC;

-- =====================================================
-- 4. QUERY PATTERNS ANALYSIS
-- =====================================================

-- Query type distribution
CREATE OR REPLACE VIEW query_type_analysis AS
SELECT 
    query_type,
    COUNT(*) as query_count,
    COUNT(DISTINCT warehouse_name) as warehouses_used,
    AVG(execution_time) as avg_execution_time,
    AVG(total_elapsed_time) as avg_total_time,
    AVG(bytes_scanned) as avg_bytes_scanned,
    AVG(rows_produced) as avg_rows_produced,
    SUM(credits_used) as total_credits
FROM snowflake.account_usage.query_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())
GROUP BY query_type
ORDER BY query_count DESC;

-- Query complexity analysis
CREATE OR REPLACE VIEW query_complexity_analysis AS
SELECT 
    warehouse_name,
    COUNT(*) as total_queries,
    AVG(execution_time) as avg_execution_time,
    AVG(bytes_scanned) as avg_bytes_scanned,
    AVG(rows_produced) as avg_rows_produced,
    -- Calculate efficiency metrics
    AVG(bytes_scanned / NULLIF(execution_time, 0)) as bytes_per_second,
    AVG(rows_produced / NULLIF(execution_time, 0)) as rows_per_second,
    -- Calculate query success rate
    COUNT(CASE WHEN error_code IS NULL THEN 1 END) / COUNT(*) as success_rate
FROM snowflake.account_usage.query_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())
GROUP BY warehouse_name
HAVING COUNT(*) > 100  -- Only include warehouses with significant query volume
ORDER BY total_queries DESC;

-- =====================================================
-- 5. SEASONALITY AND TREND ANALYSIS
-- =====================================================

-- Weekly seasonality analysis
CREATE OR REPLACE VIEW weekly_seasonality AS
SELECT 
    DAYOFWEEK(start_time) as day_of_week,
    DAYNAME(start_time) as day_name,
    AVG(credits_used) as avg_credits,
    STDDEV(credits_used) as credits_stddev,
    COUNT(*) as usage_count,
    COUNT(DISTINCT warehouse_name) as unique_warehouses
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -90, CURRENT_DATE())
GROUP BY DAYOFWEEK(start_time), DAYNAME(start_time)
ORDER BY day_of_week;

-- Monthly seasonality analysis
CREATE OR REPLACE VIEW monthly_seasonality AS
SELECT 
    MONTH(start_time) as month,
    MONTHNAME(start_time) as month_name,
    AVG(credits_used) as avg_credits,
    STDDEV(credits_used) as credits_stddev,
    COUNT(*) as usage_count,
    COUNT(DISTINCT warehouse_name) as unique_warehouses
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('year', -2, CURRENT_DATE())
GROUP BY MONTH(start_time), MONTHNAME(start_time)
ORDER BY month;

-- =====================================================
-- 6. WAREHOUSE EFFICIENCY ANALYSIS
-- =====================================================

-- Warehouse efficiency metrics
CREATE OR REPLACE VIEW warehouse_efficiency AS
SELECT 
    wmh.warehouse_name,
    COUNT(*) as usage_days,
    SUM(wmh.credits_used) as total_credits,
    COUNT(qh.query_id) as total_queries,
    AVG(qh.execution_time) as avg_execution_time,
    AVG(qh.bytes_scanned) as avg_bytes_scanned,
    -- Efficiency ratios
    SUM(wmh.credits_used) / NULLIF(COUNT(qh.query_id), 0) as credits_per_query,
    AVG(qh.bytes_scanned) / NULLIF(SUM(wmh.credits_used), 0) as bytes_per_credit,
    -- Utilization metrics
    AVG(wlh.avg_running) as avg_running_queries,
    AVG(wlh.avg_queued_load) as avg_queued_load,
    AVG(wlh.avg_blocked) as avg_blocked_queries
FROM snowflake.account_usage.warehouse_metering_history wmh
LEFT JOIN snowflake.account_usage.query_history qh
    ON wmh.warehouse_name = qh.warehouse_name
    AND DATE(wmh.start_time) = DATE(qh.start_time)
LEFT JOIN snowflake.account_usage.warehouse_load_history wlh
    ON wmh.warehouse_name = wlh.warehouse_name
    AND DATE(wmh.start_time) = DATE(wlh.start_time)
WHERE wmh.start_time >= DATEADD('day', -30, CURRENT_DATE())
GROUP BY wmh.warehouse_name
HAVING COUNT(*) > 5  -- Only include warehouses with significant usage
ORDER BY total_credits DESC;

-- =====================================================
-- 7. DATA QUALITY ASSESSMENT
-- =====================================================

-- Comprehensive data quality assessment
CREATE OR REPLACE VIEW comprehensive_data_quality AS
SELECT 
    'warehouse_metering_history' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT warehouse_name) as unique_warehouses,
    COUNT(CASE WHEN credits_used IS NULL THEN 1 END) as null_credits,
    COUNT(CASE WHEN credits_used < 0 THEN 1 END) as negative_credits,
    COUNT(CASE WHEN start_time IS NULL THEN 1 END) as null_start_time,
    COUNT(CASE WHEN end_time IS NULL THEN 1 END) as null_end_time,
    COUNT(CASE WHEN end_time < start_time THEN 1 END) as invalid_time_range,
    MIN(start_time) as earliest_record,
    MAX(start_time) as latest_record,
    DATEDIFF('day', MIN(start_time), MAX(start_time)) as data_span_days
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'query_history' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT warehouse_name) as unique_warehouses,
    COUNT(CASE WHEN execution_time IS NULL THEN 1 END) as null_execution_time,
    COUNT(CASE WHEN execution_time < 0 THEN 1 END) as negative_execution_time,
    COUNT(CASE WHEN start_time IS NULL THEN 1 END) as null_start_time,
    COUNT(CASE WHEN end_time IS NULL THEN 1 END) as null_end_time,
    COUNT(CASE WHEN end_time < start_time THEN 1 END) as invalid_time_range,
    MIN(start_time) as earliest_record,
    MAX(start_time) as latest_record,
    DATEDIFF('day', MIN(start_time), MAX(start_time)) as data_span_days
FROM snowflake.account_usage.query_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE());

-- =====================================================
-- 8. OUTLIER DETECTION
-- =====================================================

-- Detect outliers in credit usage
CREATE OR REPLACE VIEW credit_usage_outliers AS
WITH credit_stats AS (
    SELECT 
        warehouse_name,
        AVG(credits_used) as mean_credits,
        STDDEV(credits_used) as stddev_credits
    FROM snowflake.account_usage.warehouse_metering_history
    WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())
    GROUP BY warehouse_name
)
SELECT 
    wmh.warehouse_name,
    wmh.start_time,
    wmh.credits_used,
    cs.mean_credits,
    cs.stddev_credits,
    (wmh.credits_used - cs.mean_credits) / NULLIF(cs.stddev_credits, 0) as z_score,
    CASE 
        WHEN ABS((wmh.credits_used - cs.mean_credits) / NULLIF(cs.stddev_credits, 0)) > 3 THEN 'Outlier'
        ELSE 'Normal'
    END as outlier_status
FROM snowflake.account_usage.warehouse_metering_history wmh
JOIN credit_stats cs ON wmh.warehouse_name = cs.warehouse_name
WHERE wmh.start_time >= DATEADD('day', -30, CURRENT_DATE())
    AND cs.stddev_credits > 0
ORDER BY ABS((wmh.credits_used - cs.mean_credits) / cs.stddev_credits) DESC;

-- =====================================================
-- 9. WAREHOUSE LIFECYCLE ANALYSIS
-- =====================================================

-- Warehouse lifecycle events analysis
CREATE OR REPLACE VIEW warehouse_lifecycle_analysis AS
SELECT 
    warehouse_name,
    COUNT(CASE WHEN event_name = 'RESUME' THEN 1 END) as resume_count,
    COUNT(CASE WHEN event_name = 'SUSPEND' THEN 1 END) as suspend_count,
    COUNT(CASE WHEN event_name = 'RESIZE' THEN 1 END) as resize_count,
    MIN(event_timestamp) as first_event,
    MAX(event_timestamp) as last_event,
    DATEDIFF('day', MIN(event_timestamp), MAX(event_timestamp)) as lifecycle_days
FROM snowflake.account_usage.warehouse_events_history
WHERE event_timestamp >= DATEADD('day', -30, CURRENT_DATE())
GROUP BY warehouse_name
ORDER BY resume_count DESC;

-- =====================================================
-- 10. EXPLORATION SUMMARY QUERIES
-- =====================================================

-- Quick summary for data exploration
CREATE OR REPLACE VIEW exploration_summary AS
SELECT 
    'Data Overview' as category,
    'Total Warehouses' as metric,
    COUNT(DISTINCT warehouse_name) as value
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'Data Overview' as category,
    'Total Usage Records' as metric,
    COUNT(*) as value
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'Data Overview' as category,
    'Total Credits Used' as metric,
    SUM(credits_used) as value
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'Data Overview' as category,
    'Average Daily Credits' as metric,
    AVG(credits_used) as value
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'Data Quality' as category,
    'Records with Null Credits' as metric,
    COUNT(CASE WHEN credits_used IS NULL THEN 1 END) as value
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE())

UNION ALL

SELECT 
    'Data Quality' as category,
    'Records with Negative Credits' as metric,
    COUNT(CASE WHEN credits_used < 0 THEN 1 END) as value
FROM snowflake.account_usage.warehouse_metering_history
WHERE start_time >= DATEADD('day', -30, CURRENT_DATE());

-- =====================================================
-- 11. EXECUTION INSTRUCTIONS
-- =====================================================

-- To run data exploration:
-- 1. Execute all view creation statements
-- 2. Run exploration queries:
--    SELECT * FROM warehouse_usage_summary;
--    SELECT * FROM daily_usage_patterns LIMIT 10;
--    SELECT * FROM hourly_usage_patterns;
--    SELECT * FROM monthly_usage_trends;
--    SELECT * FROM warehouse_size_analysis;
--    SELECT * FROM query_type_analysis;
--    SELECT * FROM weekly_seasonality;
--    SELECT * FROM monthly_seasonality;
--    SELECT * FROM warehouse_efficiency;
--    SELECT * FROM comprehensive_data_quality;
--    SELECT * FROM exploration_summary;

-- =====================================================
-- END OF DATA EXPLORATION
-- =====================================================
