-- =====================================================
-- Phase 1: Data Foundation - Feature Engineering Framework
-- Snowflake Warehouse Credit Usage Forecasting Model
-- =====================================================

-- This script creates the feature engineering framework
-- for transforming raw data into ML-ready features

-- =====================================================
-- 1. TEMPORAL FEATURE FUNCTIONS
-- =====================================================

-- Function to extract temporal features
CREATE OR REPLACE FUNCTION extract_temporal_features(input_date DATE)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'day_of_week', DAYOFWEEK(input_date),
    'day_of_month', DAY(input_date),
    'month', MONTH(input_date),
    'quarter', QUARTER(input_date),
    'year', YEAR(input_date),
    'is_weekend', CASE WHEN DAYOFWEEK(input_date) IN (1, 7) THEN 1 ELSE 0 END,
    'is_month_start', CASE WHEN DAY(input_date) = 1 THEN 1 ELSE 0 END,
    'is_month_end', CASE WHEN input_date = LAST_DAY(input_date) THEN 1 ELSE 0 END,
    'is_quarter_start', CASE WHEN DAY(input_date) = 1 AND MONTH(input_date) IN (1,4,7,10) THEN 1 ELSE 0 END,
    'is_quarter_end', CASE WHEN input_date = LAST_DAY(input_date) AND MONTH(input_date) IN (3,6,9,12) THEN 1 ELSE 0 END,
    'is_year_start', CASE WHEN MONTH(input_date) = 1 AND DAY(input_date) = 1 THEN 1 ELSE 0 END,
    'is_year_end', CASE WHEN MONTH(input_date) = 12 AND DAY(input_date) = 31 THEN 1 ELSE 0 END,
    'week_of_year', WEEKOFYEAR(input_date),
    'day_of_year', DAYOFYEAR(input_date)
)
$$;

-- Function to calculate business days
CREATE OR REPLACE FUNCTION is_business_day(input_date DATE)
RETURNS BOOLEAN
LANGUAGE SQL
AS $$
SELECT CASE WHEN DAYOFWEEK(input_date) BETWEEN 2 AND 6 THEN TRUE ELSE FALSE END
$$;

-- Function to calculate days since last business day
CREATE OR REPLACE FUNCTION days_since_business_day(input_date DATE)
RETURNS INTEGER
LANGUAGE SQL
AS $$
SELECT CASE 
    WHEN DAYOFWEEK(input_date) = 2 THEN 3  -- Monday: 3 days since Friday
    WHEN DAYOFWEEK(input_date) = 3 THEN 1  -- Tuesday: 1 day since Monday
    WHEN DAYOFWEEK(input_date) = 4 THEN 1  -- Wednesday: 1 day since Tuesday
    WHEN DAYOFWEEK(input_date) = 5 THEN 1  -- Thursday: 1 day since Wednesday
    WHEN DAYOFWEEK(input_date) = 6 THEN 1  -- Friday: 1 day since Thursday
    ELSE 0  -- Weekend
END
$$;

-- =====================================================
-- 2. ROLLING WINDOW AGGREGATION FUNCTIONS
-- =====================================================

-- Function to calculate rolling averages
CREATE OR REPLACE FUNCTION calculate_rolling_features(
    warehouse_name VARCHAR,
    target_date DATE,
    window_days INTEGER
)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'avg_credits', AVG(total_credits_used),
    'std_credits', STDDEV(total_credits_used),
    'max_credits', MAX(total_credits_used),
    'min_credits', MIN(total_credits_used),
    'median_credits', MEDIAN(total_credits_used),
    'credits_trend_slope', REGR_SLOPE(total_credits_used, DATEDIFF('day', date, target_date)),
    'credits_trend_r2', REGR_R2(total_credits_used, DATEDIFF('day', date, target_date)),
    'credits_cv', CASE WHEN AVG(total_credits_used) > 0 THEN STDDEV(total_credits_used) / AVG(total_credits_used) ELSE 0 END
)
FROM warehouse_daily_features
WHERE warehouse_name = warehouse_name
  AND date BETWEEN DATEADD('day', -window_days, target_date) AND target_date
$$;

-- Function to calculate year-over-year features
CREATE OR REPLACE FUNCTION calculate_yoy_features(
    warehouse_name VARCHAR,
    target_date DATE
)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'yoy_credits_change', 
    CASE 
        WHEN lag_credits > 0 THEN (current_credits - lag_credits) / lag_credits
        ELSE 0 
    END,
    'yoy_credits_absolute', current_credits - lag_credits
)
FROM (
    SELECT 
        AVG(CASE WHEN YEAR(date) = YEAR(target_date) AND MONTH(date) = MONTH(target_date) THEN total_credits_used END) as current_credits,
        AVG(CASE WHEN YEAR(date) = YEAR(target_date) - 1 AND MONTH(date) = MONTH(target_date) THEN total_credits_used END) as lag_credits
    FROM warehouse_daily_features
    WHERE warehouse_name = warehouse_name
      AND date BETWEEN DATEADD('year', -1, target_date) AND target_date
)
$$;

-- =====================================================
-- 3. WAREHOUSE CONFIGURATION FEATURES
-- =====================================================

-- Function to extract warehouse configuration features
CREATE OR REPLACE FUNCTION extract_warehouse_config_features(warehouse_name VARCHAR)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'warehouse_size', warehouse_size,
    'auto_suspend_timeout', auto_suspend,
    'auto_resume', CASE WHEN auto_resume THEN 1 ELSE 0 END,
    'min_cluster_count', min_cluster_count,
    'max_cluster_count', max_cluster_count,
    'scaling_policy', scaling_policy,
    'warehouse_age_days', DATEDIFF('day', created_on, CURRENT_DATE()),
    'last_resumed_days_ago', DATEDIFF('day', resumed_on, CURRENT_DATE())
)
FROM snowflake.account_usage.warehouses
WHERE warehouse_name = warehouse_name
  AND deleted IS NULL
$$;

-- Function to calculate warehouse size numeric value
CREATE OR REPLACE FUNCTION warehouse_size_to_numeric(size_name VARCHAR)
RETURNS INTEGER
LANGUAGE SQL
AS $$
SELECT CASE 
    WHEN size_name = 'X-Small' THEN 1
    WHEN size_name = 'Small' THEN 2
    WHEN size_name = 'Medium' THEN 3
    WHEN size_name = 'Large' THEN 4
    WHEN size_name = 'X-Large' THEN 5
    WHEN size_name = '2X-Large' THEN 6
    WHEN size_name = '3X-Large' THEN 7
    WHEN size_name = '4X-Large' THEN 8
    ELSE 0
END
$$;

-- =====================================================
-- 4. PERFORMANCE AND EFFICIENCY FEATURES
-- =====================================================

-- Function to calculate warehouse performance metrics
CREATE OR REPLACE FUNCTION calculate_performance_features(
    warehouse_name VARCHAR,
    target_date DATE
)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'avg_utilization', AVG(avg_utilization),
    'max_utilization', MAX(avg_utilization),
    'avg_running_queries', AVG(avg_running),
    'max_running_queries', MAX(avg_running),
    'avg_queued_load', AVG(avg_queued_load),
    'max_queued_load', MAX(avg_queued_load),
    'avg_blocked_queries', AVG(avg_blocked),
    'max_blocked_queries', MAX(avg_blocked),
    'utilization_cv', CASE WHEN AVG(avg_utilization) > 0 THEN STDDEV(avg_utilization) / AVG(avg_utilization) ELSE 0 END
)
FROM warehouse_daily_features
WHERE warehouse_name = warehouse_name
  AND date BETWEEN DATEADD('day', -30, target_date) AND target_date
$$;

-- Function to calculate query efficiency metrics
CREATE OR REPLACE FUNCTION calculate_query_efficiency_features(
    warehouse_name VARCHAR,
    target_date DATE
)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'avg_execution_time', AVG(avg_execution_time),
    'avg_bytes_scanned', AVG(avg_bytes_scanned),
    'avg_rows_produced', AVG(avg_rows_produced),
    'total_queries', SUM(total_queries),
    'efficiency_ratio', AVG(total_credits_used / NULLIF(total_queries, 0)),
    'data_scan_efficiency', AVG(avg_bytes_scanned / NULLIF(avg_execution_time, 0)),
    'query_success_rate', AVG(query_success_rate)
)
FROM warehouse_daily_features
WHERE warehouse_name = warehouse_name
  AND date BETWEEN DATEADD('day', -30, target_date) AND target_date
$$;

-- =====================================================
-- 5. FEATURE AGGREGATION FUNCTIONS
-- =====================================================

-- Function to create daily aggregated features
CREATE OR REPLACE FUNCTION create_daily_features(
    warehouse_name VARCHAR,
    target_date DATE
)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'warehouse_name', warehouse_name,
    'date', target_date,
    'total_credits_used', COALESCE(SUM(credits_used), 0),
    'total_queries', COUNT(DISTINCT query_id),
    'avg_execution_time', AVG(execution_time),
    'total_bytes_scanned', SUM(bytes_scanned),
    'avg_rows_produced', AVG(rows_produced),
    'peak_usage_hour', HOUR(start_time),
    'idle_time_percentage', 0, -- Will be calculated separately
    'query_success_rate', COUNT(CASE WHEN error_code IS NULL THEN 1 END) / NULLIF(COUNT(*), 0)
)
FROM snowflake.account_usage.query_history
WHERE warehouse_name = warehouse_name
  AND DATE(start_time) = target_date
$$;

-- =====================================================
-- 6. FEATURE STORE TABLES
-- =====================================================

-- Create daily features table
CREATE OR REPLACE TABLE warehouse_daily_features (
    warehouse_name VARCHAR(255),
    date DATE,
    total_credits_used FLOAT,
    total_queries INTEGER,
    avg_execution_time FLOAT,
    total_bytes_scanned BIGINT,
    avg_rows_produced FLOAT,
    peak_usage_hour INTEGER,
    idle_time_percentage FLOAT,
    query_success_rate FLOAT,
    
    -- Temporal features
    day_of_week INTEGER,
    day_of_month INTEGER,
    month INTEGER,
    quarter INTEGER,
    year INTEGER,
    is_weekend BOOLEAN,
    is_month_start BOOLEAN,
    is_month_end BOOLEAN,
    is_quarter_start BOOLEAN,
    is_quarter_end BOOLEAN,
    is_year_start BOOLEAN,
    is_year_end BOOLEAN,
    week_of_year INTEGER,
    day_of_year INTEGER,
    is_business_day BOOLEAN,
    days_since_business_day INTEGER,
    
    -- Rolling averages
    credits_7day_avg FLOAT,
    credits_30day_avg FLOAT,
    credits_90day_avg FLOAT,
    credits_7day_std FLOAT,
    credits_30day_std FLOAT,
    credits_90day_std FLOAT,
    credits_7day_max FLOAT,
    credits_30day_max FLOAT,
    credits_90day_max FLOAT,
    credits_7day_min FLOAT,
    credits_30day_min FLOAT,
    credits_90day_min FLOAT,
    
    -- Trend features
    credits_trend_slope_7d FLOAT,
    credits_trend_slope_30d FLOAT,
    credits_trend_r2_7d FLOAT,
    credits_trend_r2_30d FLOAT,
    credits_cv_7d FLOAT,
    credits_cv_30d FLOAT,
    
    -- Year-over-year features
    yoy_credits_change FLOAT,
    yoy_credits_absolute FLOAT,
    
    -- Warehouse configuration features
    warehouse_size VARCHAR(50),
    warehouse_size_numeric INTEGER,
    auto_suspend_timeout INTEGER,
    auto_resume BOOLEAN,
    min_cluster_count INTEGER,
    max_cluster_count INTEGER,
    scaling_policy VARCHAR(50),
    warehouse_age_days INTEGER,
    last_resumed_days_ago INTEGER,
    
    -- Performance features
    avg_utilization FLOAT,
    max_utilization FLOAT,
    avg_running_queries FLOAT,
    max_running_queries FLOAT,
    avg_queued_load FLOAT,
    max_queued_load FLOAT,
    avg_blocked_queries FLOAT,
    max_blocked_queries FLOAT,
    utilization_cv FLOAT,
    
    -- Efficiency features
    efficiency_ratio FLOAT,
    data_scan_efficiency FLOAT,
    
    -- Metadata
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    updated_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Create warehouse configuration features table
CREATE OR REPLACE TABLE warehouse_config_features (
    warehouse_name VARCHAR(255),
    warehouse_size VARCHAR(50),
    warehouse_size_numeric INTEGER,
    auto_suspend_timeout INTEGER,
    auto_resume BOOLEAN,
    min_cluster_count INTEGER,
    max_cluster_count INTEGER,
    scaling_policy VARCHAR(50),
    created_on TIMESTAMP_NTZ,
    resumed_on TIMESTAMP_NTZ,
    warehouse_age_days INTEGER,
    last_resumed_days_ago INTEGER,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    updated_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- =====================================================
-- 7. FEATURE ENGINEERING PROCEDURES
-- =====================================================

-- Procedure to populate daily features
CREATE OR REPLACE PROCEDURE populate_daily_features(target_date DATE)
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    result STRING;
    warehouse_name VARCHAR;
    warehouse_cursor CURSOR FOR 
        SELECT DISTINCT warehouse_name 
        FROM snowflake.account_usage.warehouse_metering_history 
        WHERE DATE(start_time) = target_date;
BEGIN
    -- Clear existing data for the target date
    DELETE FROM warehouse_daily_features WHERE date = target_date;
    
    -- Process each warehouse
    FOR warehouse_record IN warehouse_cursor DO
        warehouse_name := warehouse_record.warehouse_name;
        
        -- Insert daily features for the warehouse
        INSERT INTO warehouse_daily_features (
            warehouse_name, date, total_credits_used, total_queries,
            avg_execution_time, total_bytes_scanned, avg_rows_produced,
            peak_usage_hour, idle_time_percentage, query_success_rate,
            day_of_week, day_of_month, month, quarter, year,
            is_weekend, is_month_start, is_month_end, is_quarter_start,
            is_quarter_end, is_year_start, is_year_end, week_of_year,
            day_of_year, is_business_day, days_since_business_day,
            credits_7day_avg, credits_30day_avg, credits_90day_avg,
            credits_7day_std, credits_30day_std, credits_90day_std,
            credits_7day_max, credits_30day_max, credits_90day_max,
            credits_7day_min, credits_30day_min, credits_90day_min,
            credits_trend_slope_7d, credits_trend_slope_30d,
            credits_trend_r2_7d, credits_trend_r2_30d,
            credits_cv_7d, credits_cv_30d, yoy_credits_change,
            yoy_credits_absolute, warehouse_size, warehouse_size_numeric,
            auto_suspend_timeout, auto_resume, min_cluster_count,
            max_cluster_count, scaling_policy, warehouse_age_days,
            last_resumed_days_ago, avg_utilization, max_utilization,
            avg_running_queries, max_running_queries, avg_queued_load,
            max_queued_load, avg_blocked_queries, max_blocked_queries,
            utilization_cv, efficiency_ratio, data_scan_efficiency
        )
        SELECT 
            warehouse_name,
            target_date,
            COALESCE(SUM(wmh.credits_used), 0),
            COUNT(DISTINCT qh.query_id),
            AVG(qh.execution_time),
            SUM(qh.bytes_scanned),
            AVG(qh.rows_produced),
            HOUR(wmh.start_time),
            0, -- idle_time_percentage (to be calculated)
            COUNT(CASE WHEN qh.error_code IS NULL THEN 1 END) / NULLIF(COUNT(qh.query_id), 0),
            -- Temporal features
            DAYOFWEEK(target_date),
            DAY(target_date),
            MONTH(target_date),
            QUARTER(target_date),
            YEAR(target_date),
            CASE WHEN DAYOFWEEK(target_date) IN (1, 7) THEN TRUE ELSE FALSE END,
            CASE WHEN DAY(target_date) = 1 THEN TRUE ELSE FALSE END,
            CASE WHEN target_date = LAST_DAY(target_date) THEN TRUE ELSE FALSE END,
            CASE WHEN DAY(target_date) = 1 AND MONTH(target_date) IN (1,4,7,10) THEN TRUE ELSE FALSE END,
            CASE WHEN target_date = LAST_DAY(target_date) AND MONTH(target_date) IN (3,6,9,12) THEN TRUE ELSE FALSE END,
            CASE WHEN MONTH(target_date) = 1 AND DAY(target_date) = 1 THEN TRUE ELSE FALSE END,
            CASE WHEN MONTH(target_date) = 12 AND DAY(target_date) = 31 THEN TRUE ELSE FALSE END,
            WEEKOFYEAR(target_date),
            DAYOFYEAR(target_date),
            CASE WHEN DAYOFWEEK(target_date) BETWEEN 2 AND 6 THEN TRUE ELSE FALSE END,
            CASE 
                WHEN DAYOFWEEK(target_date) = 2 THEN 3
                WHEN DAYOFWEEK(target_date) = 3 THEN 1
                WHEN DAYOFWEEK(target_date) = 4 THEN 1
                WHEN DAYOFWEEK(target_date) = 5 THEN 1
                WHEN DAYOFWEEK(target_date) = 6 THEN 1
                ELSE 0
            END,
            -- Rolling averages (7-day)
            AVG(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ),
            -- Rolling averages (30-day)
            AVG(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
            ),
            -- Rolling averages (90-day)
            AVG(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
            ),
            -- Standard deviations
            STDDEV(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ),
            STDDEV(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
            ),
            STDDEV(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
            ),
            -- Max values
            MAX(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ),
            MAX(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
            ),
            MAX(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
            ),
            -- Min values
            MIN(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ),
            MIN(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
            ),
            MIN(SUM(wmh.credits_used)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
            ),
            -- Trend features
            REGR_SLOPE(SUM(wmh.credits_used), DATEDIFF('day', DATE(wmh.start_time), target_date)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ),
            REGR_SLOPE(SUM(wmh.credits_used), DATEDIFF('day', DATE(wmh.start_time), target_date)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
            ),
            REGR_R2(SUM(wmh.credits_used), DATEDIFF('day', DATE(wmh.start_time), target_date)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ),
            REGR_R2(SUM(wmh.credits_used), DATEDIFF('day', DATE(wmh.start_time), target_date)) OVER (
                PARTITION BY wmh.warehouse_name 
                ORDER BY DATE(wmh.start_time) 
                ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
            ),
            -- Coefficient of variation
            CASE 
                WHEN AVG(SUM(wmh.credits_used)) OVER (
                    PARTITION BY wmh.warehouse_name 
                    ORDER BY DATE(wmh.start_time) 
                    ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
                ) > 0 
                THEN STDDEV(SUM(wmh.credits_used)) OVER (
                    PARTITION BY wmh.warehouse_name 
                    ORDER BY DATE(wmh.start_time) 
                    ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
                ) / AVG(SUM(wmh.credits_used)) OVER (
                    PARTITION BY wmh.warehouse_name 
                    ORDER BY DATE(wmh.start_time) 
                    ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
                )
                ELSE 0 
            END,
            CASE 
                WHEN AVG(SUM(wmh.credits_used)) OVER (
                    PARTITION BY wmh.warehouse_name 
                    ORDER BY DATE(wmh.start_time) 
                    ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
                ) > 0 
                THEN STDDEV(SUM(wmh.credits_used)) OVER (
                    PARTITION BY wmh.warehouse_name 
                    ORDER BY DATE(wmh.start_time) 
                    ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
                ) / AVG(SUM(wmh.credits_used)) OVER (
                    PARTITION BY wmh.warehouse_name 
                    ORDER BY DATE(wmh.start_time) 
                    ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
                )
                ELSE 0 
            END,
            -- Year-over-year features (simplified)
            0, -- yoy_credits_change (to be calculated separately)
            0, -- yoy_credits_absolute (to be calculated separately)
            -- Warehouse configuration
            w.warehouse_size,
            CASE 
                WHEN w.warehouse_size = 'X-Small' THEN 1
                WHEN w.warehouse_size = 'Small' THEN 2
                WHEN w.warehouse_size = 'Medium' THEN 3
                WHEN w.warehouse_size = 'Large' THEN 4
                WHEN w.warehouse_size = 'X-Large' THEN 5
                WHEN w.warehouse_size = '2X-Large' THEN 6
                WHEN w.warehouse_size = '3X-Large' THEN 7
                WHEN w.warehouse_size = '4X-Large' THEN 8
                ELSE 0
            END,
            w.auto_suspend,
            w.auto_resume,
            w.min_cluster_count,
            w.max_cluster_count,
            w.scaling_policy,
            DATEDIFF('day', w.created_on, CURRENT_DATE()),
            DATEDIFF('day', w.resumed_on, CURRENT_DATE()),
            -- Performance features (from warehouse load history)
            AVG(wlh.avg_running),
            MAX(wlh.avg_running),
            AVG(wlh.avg_running),
            MAX(wlh.avg_running),
            AVG(wlh.avg_queued_load),
            MAX(wlh.avg_queued_load),
            AVG(wlh.avg_blocked),
            MAX(wlh.avg_blocked),
            CASE 
                WHEN AVG(wlh.avg_running) > 0 
                THEN STDDEV(wlh.avg_running) / AVG(wlh.avg_running) 
                ELSE 0 
            END,
            -- Efficiency features
            AVG(SUM(wmh.credits_used) / NULLIF(COUNT(DISTINCT qh.query_id), 0)),
            AVG(SUM(qh.bytes_scanned) / NULLIF(AVG(qh.execution_time), 0))
        FROM snowflake.account_usage.warehouse_metering_history wmh
        LEFT JOIN snowflake.account_usage.query_history qh
            ON wmh.warehouse_name = qh.warehouse_name
            AND DATE(wmh.start_time) = DATE(qh.start_time)
        LEFT JOIN snowflake.account_usage.warehouses w
            ON wmh.warehouse_name = w.warehouse_name
        LEFT JOIN snowflake.account_usage.warehouse_load_history wlh
            ON wmh.warehouse_name = wlh.warehouse_name
            AND DATE(wmh.start_time) = DATE(wlh.start_time)
        WHERE wmh.warehouse_name = warehouse_name
          AND DATE(wmh.start_time) = target_date
        GROUP BY wmh.warehouse_name, w.warehouse_size, w.auto_suspend, w.auto_resume,
                 w.min_cluster_count, w.max_cluster_count, w.scaling_policy,
                 w.created_on, w.resumed_on;
    END FOR;
    
    result := 'Daily features populated successfully for ' || target_date;
    RETURN result;
END;
$$;

-- =====================================================
-- 8. FEATURE VALIDATION PROCEDURES
-- =====================================================

-- Procedure to validate feature quality
CREATE OR REPLACE PROCEDURE validate_feature_quality()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    validation_results STRING;
    total_records INTEGER;
    null_records INTEGER;
    negative_records INTEGER;
    outlier_records INTEGER;
BEGIN
    -- Count total records
    SELECT COUNT(*) INTO total_records FROM warehouse_daily_features;
    
    -- Count records with null values in critical fields
    SELECT COUNT(*) INTO null_records 
    FROM warehouse_daily_features 
    WHERE total_credits_used IS NULL OR warehouse_name IS NULL OR date IS NULL;
    
    -- Count records with negative values
    SELECT COUNT(*) INTO negative_records 
    FROM warehouse_daily_features 
    WHERE total_credits_used < 0 OR total_queries < 0;
    
    -- Count potential outliers (credits > 3 standard deviations from mean)
    SELECT COUNT(*) INTO outlier_records
    FROM warehouse_daily_features wdf
    WHERE ABS(wdf.total_credits_used - (
        SELECT AVG(total_credits_used) FROM warehouse_daily_features
    )) > 3 * (
        SELECT STDDEV(total_credits_used) FROM warehouse_daily_features
    );
    
    validation_results := 'Feature Quality Validation Results:' || CHAR(10) ||
                         'Total Records: ' || total_records || CHAR(10) ||
                         'Null Records: ' || null_records || CHAR(10) ||
                         'Negative Records: ' || negative_records || CHAR(10) ||
                         'Potential Outliers: ' || outlier_records || CHAR(10) ||
                         'Data Quality Score: ' || ROUND((1 - (null_records + negative_records) / NULLIF(total_records, 0)) * 100, 2) || '%';
    
    RETURN validation_results;
END;
$$;

-- =====================================================
-- 9. EXECUTION INSTRUCTIONS
-- =====================================================

-- To set up the feature engineering framework:
-- 1. Execute all function and table creation statements
-- 2. Populate warehouse configuration features:
--    INSERT INTO warehouse_config_features
--    SELECT warehouse_name, warehouse_size, warehouse_size_numeric,
--           auto_suspend, auto_resume, min_cluster_count, max_cluster_count,
--           scaling_policy, created_on, resumed_on, warehouse_age_days,
--           last_resumed_days_ago
--    FROM snowflake.account_usage.warehouses
--    WHERE deleted IS NULL;
-- 3. Populate daily features for a specific date:
--    CALL populate_daily_features('2025-09-09');
-- 4. Validate feature quality:
--    CALL validate_feature_quality();

-- =====================================================
-- END OF FEATURE ENGINEERING FRAMEWORK
-- =====================================================
