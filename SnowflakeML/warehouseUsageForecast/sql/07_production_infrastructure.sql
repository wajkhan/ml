-- =====================================================
-- Phase 3: Production Deployment - Infrastructure Setup
-- Snowflake Warehouse Credit Usage Forecasting Model
-- =====================================================

-- This script sets up production infrastructure for model serving,
-- monitoring, and deployment in Snowflake

-- =====================================================
-- 1. PRODUCTION DATABASE AND SCHEMA SETUP
-- =====================================================

-- Create production database
CREATE DATABASE IF NOT EXISTS WAREHOUSE_FORECAST_PROD;


-- Create production schemas
CREATE SCHEMA IF NOT EXISTS WAREHOUSE_FORECAST_PROD.MODELS;
CREATE SCHEMA IF NOT EXISTS WAREHOUSE_FORECAST_PROD.SERVING;
CREATE SCHEMA IF NOT EXISTS WAREHOUSE_FORECAST_PROD.MONITORING;
CREATE SCHEMA IF NOT EXISTS WAREHOUSE_FORECAST_PROD.APPS;
CREATE SCHEMA IF NOT EXISTS WAREHOUSE_FORECAST_PROD.CONFIG;

-- =====================================================
-- 2. PRODUCTION ROLES AND PERMISSIONS
-- =====================================================

-- Create production roles
CREATE ROLE IF NOT EXISTS WAREHOUSE_FORECAST_PROD_ADMIN;
CREATE ROLE IF NOT EXISTS WAREHOUSE_FORECAST_PROD_SERVING;
CREATE ROLE IF NOT EXISTS WAREHOUSE_FORECAST_PROD_MONITORING;
CREATE ROLE IF NOT EXISTS WAREHOUSE_FORECAST_PROD_APP_USER;

-- Grant database permissions
GRANT USAGE ON DATABASE WAREHOUSE_FORECAST_PROD TO ROLE WAREHOUSE_FORECAST_PROD_ADMIN;
GRANT USAGE ON DATABASE WAREHOUSE_FORECAST_PROD TO ROLE WAREHOUSE_FORECAST_PROD_SERVING;
GRANT USAGE ON DATABASE WAREHOUSE_FORECAST_PROD TO ROLE WAREHOUSE_FORECAST_PROD_MONITORING;
GRANT USAGE ON DATABASE WAREHOUSE_FORECAST_PROD TO ROLE WAREHOUSE_FORECAST_PROD_APP_USER;

-- Grant schema permissions
GRANT ALL PRIVILEGES ON SCHEMA WAREHOUSE_FORECAST_PROD.MODELS TO ROLE WAREHOUSE_FORECAST_PROD_ADMIN;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.MODELS TO ROLE WAREHOUSE_FORECAST_PROD_SERVING;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.MODELS TO ROLE WAREHOUSE_FORECAST_PROD_MONITORING;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.MODELS TO ROLE WAREHOUSE_FORECAST_PROD_APP_USER;

GRANT ALL PRIVILEGES ON SCHEMA WAREHOUSE_FORECAST_PROD.SERVING TO ROLE WAREHOUSE_FORECAST_PROD_ADMIN;
GRANT ALL PRIVILEGES ON SCHEMA WAREHOUSE_FORECAST_PROD.SERVING TO ROLE WAREHOUSE_FORECAST_PROD_SERVING;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.SERVING TO ROLE WAREHOUSE_FORECAST_PROD_MONITORING;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.SERVING TO ROLE WAREHOUSE_FORECAST_PROD_APP_USER;

GRANT ALL PRIVILEGES ON SCHEMA WAREHOUSE_FORECAST_PROD.MONITORING TO ROLE WAREHOUSE_FORECAST_PROD_ADMIN;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.MONITORING TO ROLE WAREHOUSE_FORECAST_PROD_SERVING;
GRANT ALL PRIVILEGES ON SCHEMA WAREHOUSE_FORECAST_PROD.MONITORING TO ROLE WAREHOUSE_FORECAST_PROD_MONITORING;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.MONITORING TO ROLE WAREHOUSE_FORECAST_PROD_APP_USER;

GRANT ALL PRIVILEGES ON SCHEMA WAREHOUSE_FORECAST_PROD.APPS TO ROLE WAREHOUSE_FORECAST_PROD_ADMIN;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.APPS TO ROLE WAREHOUSE_FORECAST_PROD_SERVING;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.APPS TO ROLE WAREHOUSE_FORECAST_PROD_MONITORING;
GRANT ALL PRIVILEGES ON SCHEMA WAREHOUSE_FORECAST_PROD.APPS TO ROLE WAREHOUSE_FORECAST_PROD_APP_USER;

GRANT ALL PRIVILEGES ON SCHEMA WAREHOUSE_FORECAST_PROD.CONFIG TO ROLE WAREHOUSE_FORECAST_PROD_ADMIN;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.CONFIG TO ROLE WAREHOUSE_FORECAST_PROD_SERVING;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.CONFIG TO ROLE WAREHOUSE_FORECAST_PROD_MONITORING;
GRANT USAGE ON SCHEMA WAREHOUSE_FORECAST_PROD.CONFIG TO ROLE WAREHOUSE_FORECAST_PROD_APP_USER;

-- =====================================================
-- 3. MODEL SERVING INFRASTRUCTURE
-- =====================================================

-- Create model serving configuration table
CREATE OR REPLACE TABLE WAREHOUSE_FORECAST_PROD.CONFIG.MODEL_SERVING_CONFIG (
    config_id VARCHAR(255) PRIMARY KEY,
    warehouse_name VARCHAR(255),
    model_type VARCHAR(50),
    model_name VARCHAR(255),
    is_active BOOLEAN DEFAULT TRUE,
    serving_endpoint VARCHAR(500),
    prediction_horizon INTEGER DEFAULT 30,
    confidence_level FLOAT DEFAULT 0.95,
    max_prediction_days INTEGER DEFAULT 365,
    retry_count INTEGER DEFAULT 3,
    timeout_seconds INTEGER DEFAULT 300,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    updated_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    created_by VARCHAR(255) DEFAULT CURRENT_USER(),
    updated_by VARCHAR(255) DEFAULT CURRENT_USER()
);

-- Create model serving requests table
CREATE OR REPLACE TABLE WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS (
    request_id VARCHAR(255) PRIMARY KEY,
    warehouse_name VARCHAR(255),
    model_type VARCHAR(50),
    prediction_horizon INTEGER,
    request_timestamp TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    response_timestamp TIMESTAMP_NTZ,
    status VARCHAR(50), -- PENDING, PROCESSING, COMPLETED, FAILED
    error_message TEXT,
    execution_time_ms INTEGER,
    prediction_count INTEGER,
    request_metadata OBJECT,
    response_metadata OBJECT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Create model serving responses table
CREATE OR REPLACE TABLE WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES (
    response_id VARCHAR(255) PRIMARY KEY,
    request_id VARCHAR(255),
    warehouse_name VARCHAR(255),
    forecast_date DATE,
    predicted_credits FLOAT,
    confidence_lower FLOAT,
    confidence_upper FLOAT,
    model_name VARCHAR(255),
    prediction_metadata OBJECT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (request_id) REFERENCES WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS(request_id)
);

-- Create model serving cache table
CREATE OR REPLACE TABLE WAREHOUSE_FORECAST_PROD.SERVING.SERVING_CACHE (
    cache_key VARCHAR(500) PRIMARY KEY,
    warehouse_name VARCHAR(255),
    model_type VARCHAR(50),
    prediction_horizon INTEGER,
    cache_timestamp TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    expiry_timestamp TIMESTAMP_NTZ,
    prediction_data OBJECT,
    cache_metadata OBJECT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- =====================================================
-- 4. MODEL SERVING FUNCTIONS
-- =====================================================

-- Function to get active model configuration
CREATE OR REPLACE FUNCTION WAREHOUSE_FORECAST_PROD.SERVING.get_active_model_config(
    warehouse_name VARCHAR,
    model_type VARCHAR DEFAULT NULL
)
RETURNS TABLE (
    config_id VARCHAR,
    warehouse_name VARCHAR,
    model_type VARCHAR,
    model_name VARCHAR,
    serving_endpoint VARCHAR,
    prediction_horizon INTEGER,
    confidence_level FLOAT,
    max_prediction_days INTEGER
)
LANGUAGE SQL
AS
$$
SELECT 
    config_id,
    warehouse_name,
    model_type,
    model_name,
    serving_endpoint,
    prediction_horizon,
    confidence_level,
    max_prediction_days
FROM WAREHOUSE_FORECAST_PROD.CONFIG.MODEL_SERVING_CONFIG
WHERE warehouse_name = warehouse_name
  AND is_active = TRUE
  AND (model_type = model_type OR model_type IS NULL)
ORDER BY updated_at DESC
LIMIT 1
$$;

-- Function to generate prediction request ID
CREATE OR REPLACE FUNCTION WAREHOUSE_FORECAST_PROD.SERVING.generate_request_id()
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
SELECT 'REQ_' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD_HH24MISS') || '_' || 
       TO_CHAR(UNIFORM(1, 9999, RANDOM()), '0000')
$$;

-- Function to check cache for existing predictions
CREATE OR REPLACE FUNCTION WAREHOUSE_FORECAST_PROD.SERVING.check_prediction_cache(
    warehouse_name VARCHAR,
    model_type VARCHAR,
    prediction_horizon INTEGER
)
RETURNS TABLE (
    cache_key VARCHAR,
    prediction_data OBJECT,
    is_valid BOOLEAN
)
LANGUAGE SQL
AS
$$
SELECT 
    cache_key,
    prediction_data,
    CASE 
        WHEN expiry_timestamp > CURRENT_TIMESTAMP() THEN TRUE
        ELSE FALSE
    END as is_valid
FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_CACHE
WHERE warehouse_name = warehouse_name
  AND model_type = model_type
  AND prediction_horizon = prediction_horizon
  AND expiry_timestamp > CURRENT_TIMESTAMP()
ORDER BY cache_timestamp DESC
LIMIT 1
$$;

-- =====================================================
-- 5. MODEL SERVING PROCEDURES
-- =====================================================

-- Procedure to serve predictions with caching
CREATE OR REPLACE PROCEDURE WAREHOUSE_FORECAST_PROD.SERVING.serve_predictions(
    warehouse_name VARCHAR,
    model_type VARCHAR,
    prediction_horizon INTEGER,
    use_cache BOOLEAN DEFAULT TRUE
)
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    request_id VARCHAR;
    config_record RECORD;
    cache_record RECORD;
    start_time TIMESTAMP_NTZ;
    end_time TIMESTAMP_NTZ;
    execution_time INTEGER;
    prediction_count INTEGER;
    result STRING;
BEGIN
    -- Generate request ID
    SELECT WAREHOUSE_FORECAST_PROD.SERVING.generate_request_id() INTO request_id;
    
    -- Record start time
    start_time := CURRENT_TIMESTAMP();
    
    -- Get model configuration
    SELECT * INTO config_record
    FROM WAREHOUSE_FORECAST_PROD.SERVING.get_active_model_config(warehouse_name, model_type);
    
    -- Check cache if enabled
    IF use_cache THEN
        SELECT * INTO cache_record
        FROM WAREHOUSE_FORECAST_PROD.SERVING.check_prediction_cache(warehouse_name, model_type, prediction_horizon);
        
        IF cache_record.is_valid THEN
            -- Return cached predictions
            INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES (
                response_id, request_id, warehouse_name, forecast_date, 
                predicted_credits, confidence_lower, confidence_upper, 
                model_name, prediction_metadata
            )
            SELECT 
                'RESP_' || request_id || '_' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY 1), '0000'),
                request_id,
                warehouse_name,
                forecast_date,
                predicted_credits,
                confidence_lower,
                confidence_upper,
                model_name,
                prediction_metadata
            FROM TABLE(FLATTEN(INPUT => cache_record.prediction_data));
            
            -- Record successful request
            INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS (
                request_id, warehouse_name, model_type, prediction_horizon,
                response_timestamp, status, execution_time_ms, prediction_count,
                request_metadata, response_metadata
            )
            VALUES (
                request_id, warehouse_name, model_type, prediction_horizon,
                CURRENT_TIMESTAMP(), 'COMPLETED', 
                DATEDIFF('millisecond', start_time, CURRENT_TIMESTAMP()),
                (SELECT COUNT(*) FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES WHERE request_id = request_id),
                OBJECT_CONSTRUCT('use_cache', TRUE, 'cache_key', cache_record.cache_key),
                OBJECT_CONSTRUCT('source', 'cache', 'cache_timestamp', cache_record.cache_timestamp)
            );
            
            result := 'Predictions served from cache for warehouse: ' || warehouse_name;
            RETURN result;
        END IF;
    END IF;
    
    -- Generate new predictions based on model type
    CASE config_record.model_type
        WHEN 'PROPHET' THEN
            INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES (
                response_id, request_id, warehouse_name, forecast_date, 
                predicted_credits, confidence_lower, confidence_upper, 
                model_name, prediction_metadata
            )
            SELECT 
                'RESP_' || request_id || '_' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY forecast_date), '0000'),
                request_id,
                warehouse_name,
                forecast_date,
                predicted_credits,
                confidence_lower,
                confidence_upper,
                model_name,
                OBJECT_CONSTRUCT('model_type', 'PROPHET', 'prediction_horizon', prediction_horizon)
            FROM TABLE(predict_prophet(warehouse_name, prediction_horizon));
            
        WHEN 'ARIMA' THEN
            INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES (
                response_id, request_id, warehouse_name, forecast_date, 
                predicted_credits, confidence_lower, confidence_upper, 
                model_name, prediction_metadata
            )
            SELECT 
                'RESP_' || request_id || '_' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY forecast_date), '0000'),
                request_id,
                warehouse_name,
                forecast_date,
                predicted_credits,
                confidence_lower,
                confidence_upper,
                model_name,
                OBJECT_CONSTRUCT('model_type', 'ARIMA', 'prediction_horizon', prediction_horizon)
            FROM TABLE(predict_arima(warehouse_name, prediction_horizon));
            
        WHEN 'XGBOOST' THEN
            INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES (
                response_id, request_id, warehouse_name, forecast_date, 
                predicted_credits, confidence_lower, confidence_upper, 
                model_name, prediction_metadata
            )
            SELECT 
                'RESP_' || request_id || '_' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY forecast_date), '0000'),
                request_id,
                warehouse_name,
                forecast_date,
                predicted_credits,
                confidence_lower,
                confidence_upper,
                model_name,
                OBJECT_CONSTRUCT('model_type', 'XGBOOST', 'prediction_horizon', prediction_horizon)
            FROM TABLE(predict_xgboost(warehouse_name, prediction_horizon));
            
        WHEN 'STACKING_ENSEMBLE' THEN
            INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES (
                response_id, request_id, warehouse_name, forecast_date, 
                predicted_credits, confidence_lower, confidence_upper, 
                model_name, prediction_metadata
            )
            SELECT 
                'RESP_' || request_id || '_' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY forecast_date), '0000'),
                request_id,
                warehouse_name,
                forecast_date,
                predicted_credits,
                confidence_lower,
                confidence_upper,
                model_name,
                OBJECT_CONSTRUCT('model_type', 'STACKING_ENSEMBLE', 'prediction_horizon', prediction_horizon)
            FROM TABLE(predict_stacking_ensemble(warehouse_name, prediction_horizon));
            
        ELSE
            -- Default to weighted average ensemble
            INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES (
                response_id, request_id, warehouse_name, forecast_date, 
                predicted_credits, confidence_lower, confidence_upper, 
                model_name, prediction_metadata
            )
            SELECT 
                'RESP_' || request_id || '_' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY forecast_date), '0000'),
                request_id,
                warehouse_name,
                forecast_date,
                predicted_credits,
                confidence_lower,
                confidence_upper,
                model_name,
                OBJECT_CONSTRUCT('model_type', 'WEIGHTED_AVERAGE', 'prediction_horizon', prediction_horizon)
            FROM TABLE(predict_voting_ensemble(warehouse_name, prediction_horizon));
    END CASE;
    
    -- Cache the predictions if caching is enabled
    IF use_cache THEN
        INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_CACHE (
            cache_key, warehouse_name, model_type, prediction_horizon,
            expiry_timestamp, prediction_data, cache_metadata
        )
        SELECT 
            'CACHE_' || warehouse_name || '_' || model_type || '_' || prediction_horizon || '_' || 
            TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD_HH24'),
            warehouse_name,
            model_type,
            prediction_horizon,
            DATEADD('hour', 1, CURRENT_TIMESTAMP()), -- 1 hour cache expiry
            OBJECT_CONSTRUCT(
                'predictions', ARRAY_AGG(
                    OBJECT_CONSTRUCT(
                        'forecast_date', forecast_date,
                        'predicted_credits', predicted_credits,
                        'confidence_lower', confidence_lower,
                        'confidence_upper', confidence_upper,
                        'model_name', model_name
                    )
                )
            ),
            OBJECT_CONSTRUCT(
                'cache_timestamp', CURRENT_TIMESTAMP(),
                'prediction_count', COUNT(*),
                'model_type', model_type
            )
        FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES
        WHERE request_id = request_id;
    END IF;
    
    -- Record end time and execution metrics
    end_time := CURRENT_TIMESTAMP();
    execution_time := DATEDIFF('millisecond', start_time, end_time);
    prediction_count := (SELECT COUNT(*) FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES WHERE request_id = request_id);
    
    -- Record successful request
    INSERT INTO WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS (
        request_id, warehouse_name, model_type, prediction_horizon,
        response_timestamp, status, execution_time_ms, prediction_count,
        request_metadata, response_metadata
    )
    VALUES (
        request_id, warehouse_name, model_type, prediction_horizon,
        end_time, 'COMPLETED', execution_time, prediction_count,
        OBJECT_CONSTRUCT('use_cache', use_cache, 'model_config', config_record.config_id),
        OBJECT_CONSTRUCT('source', 'model', 'execution_time_ms', execution_time)
    );
    
    result := 'Predictions generated successfully for warehouse: ' || warehouse_name || 
              ' (Request ID: ' || request_id || ', Execution Time: ' || execution_time || 'ms)';
    
    RETURN result;
END;
$$;

-- =====================================================
-- 6. MONITORING INFRASTRUCTURE
-- =====================================================

-- Create monitoring configuration table
CREATE OR REPLACE TABLE WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_CONFIG (
    config_id VARCHAR(255) PRIMARY KEY,
    metric_name VARCHAR(255),
    metric_type VARCHAR(50), -- PERFORMANCE, ACCURACY, AVAILABILITY, COST
    threshold_value FLOAT,
    threshold_operator VARCHAR(10), -- GT, LT, EQ, GTE, LTE
    alert_enabled BOOLEAN DEFAULT TRUE,
    alert_frequency_minutes INTEGER DEFAULT 60,
    notification_channels ARRAY,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    updated_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Create monitoring metrics table
CREATE OR REPLACE TABLE WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS (
    metric_id VARCHAR(255) PRIMARY KEY,
    metric_name VARCHAR(255),
    metric_type VARCHAR(50),
    metric_value FLOAT,
    metric_timestamp TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    warehouse_name VARCHAR(255),
    model_type VARCHAR(50),
    metric_metadata OBJECT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Create monitoring alerts table
CREATE OR REPLACE TABLE WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS (
    alert_id VARCHAR(255) PRIMARY KEY,
    metric_name VARCHAR(255),
    alert_type VARCHAR(50), -- THRESHOLD_BREACH, ANOMALY, ERROR
    alert_severity VARCHAR(20), -- LOW, MEDIUM, HIGH, CRITICAL
    alert_message TEXT,
    metric_value FLOAT,
    threshold_value FLOAT,
    warehouse_name VARCHAR(255),
    model_type VARCHAR(50),
    alert_timestamp TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    acknowledged BOOLEAN DEFAULT FALSE,
    acknowledged_by VARCHAR(255),
    acknowledged_at TIMESTAMP_NTZ,
    resolved BOOLEAN DEFAULT FALSE,
    resolved_by VARCHAR(255),
    resolved_at TIMESTAMP_NTZ,
    alert_metadata OBJECT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- =====================================================
-- 7. MONITORING PROCEDURES
-- =====================================================

-- Procedure to collect serving performance metrics
CREATE OR REPLACE PROCEDURE WAREHOUSE_FORECAST_PROD.MONITORING.collect_serving_metrics()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    result STRING;
    metric_count INTEGER;
BEGIN
    -- Collect average response time metrics
    INSERT INTO WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS (
        metric_id, metric_name, metric_type, metric_value, 
        warehouse_name, model_type, metric_metadata
    )
    SELECT 
        'METRIC_' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD_HH24MISS') || '_' || 
        TO_CHAR(UNIFORM(1, 9999, RANDOM()), '0000'),
        'AVG_RESPONSE_TIME_MS',
        'PERFORMANCE',
        AVG(execution_time_ms),
        warehouse_name,
        model_type,
        OBJECT_CONSTRUCT(
            'metric_period', '1_hour',
            'request_count', COUNT(*),
            'min_response_time', MIN(execution_time_ms),
            'max_response_time', MAX(execution_time_ms)
        )
    FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS
    WHERE request_timestamp >= DATEADD('hour', -1, CURRENT_TIMESTAMP())
      AND status = 'COMPLETED'
    GROUP BY warehouse_name, model_type;
    
    -- Collect success rate metrics
    INSERT INTO WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS (
        metric_id, metric_name, metric_type, metric_value, 
        warehouse_name, model_type, metric_metadata
    )
    SELECT 
        'METRIC_' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD_HH24MISS') || '_' || 
        TO_CHAR(UNIFORM(1, 9999, RANDOM()), '0000'),
        'SUCCESS_RATE_PERCENT',
        'AVAILABILITY',
        (COUNT(CASE WHEN status = 'COMPLETED' THEN 1 END) * 100.0 / COUNT(*)),
        warehouse_name,
        model_type,
        OBJECT_CONSTRUCT(
            'metric_period', '1_hour',
            'total_requests', COUNT(*),
            'successful_requests', COUNT(CASE WHEN status = 'COMPLETED' THEN 1 END),
            'failed_requests', COUNT(CASE WHEN status = 'FAILED' THEN 1 END)
        )
    FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS
    WHERE request_timestamp >= DATEADD('hour', -1, CURRENT_TIMESTAMP())
    GROUP BY warehouse_name, model_type;
    
    -- Collect prediction volume metrics
    INSERT INTO WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS (
        metric_id, metric_name, metric_type, metric_value, 
        warehouse_name, model_type, metric_metadata
    )
    SELECT 
        'METRIC_' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD_HH24MISS') || '_' || 
        TO_CHAR(UNIFORM(1, 9999, RANDOM()), '0000'),
        'PREDICTION_VOLUME',
        'PERFORMANCE',
        SUM(prediction_count),
        warehouse_name,
        model_type,
        OBJECT_CONSTRUCT(
            'metric_period', '1_hour',
            'request_count', COUNT(*),
            'avg_predictions_per_request', AVG(prediction_count)
        )
    FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS
    WHERE request_timestamp >= DATEADD('hour', -1, CURRENT_TIMESTAMP())
      AND status = 'COMPLETED'
    GROUP BY warehouse_name, model_type;
    
    metric_count := (SELECT COUNT(*) FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS 
                     WHERE metric_timestamp >= DATEADD('minute', -5, CURRENT_TIMESTAMP()));
    
    result := 'Serving metrics collected successfully. Total metrics: ' || metric_count;
    
    RETURN result;
END;
$$;

-- Procedure to check monitoring thresholds and generate alerts
CREATE OR REPLACE PROCEDURE WAREHOUSE_FORECAST_PROD.MONITORING.check_thresholds()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    result STRING;
    alert_count INTEGER;
BEGIN
    -- Check response time thresholds
    INSERT INTO WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS (
        alert_id, metric_name, alert_type, alert_severity, alert_message,
        metric_value, threshold_value, warehouse_name, model_type, alert_metadata
    )
    SELECT 
        'ALERT_' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD_HH24MISS') || '_' || 
        TO_CHAR(UNIFORM(1, 9999, RANDOM()), '0000'),
        'AVG_RESPONSE_TIME_MS',
        'THRESHOLD_BREACH',
        CASE 
            WHEN m.metric_value > 10000 THEN 'CRITICAL'
            WHEN m.metric_value > 5000 THEN 'HIGH'
            WHEN m.metric_value > 2000 THEN 'MEDIUM'
            ELSE 'LOW'
        END,
        'Response time threshold breached: ' || m.metric_value || 'ms > ' || c.threshold_value || 'ms',
        m.metric_value,
        c.threshold_value,
        m.warehouse_name,
        m.model_type,
        OBJECT_CONSTRUCT(
            'threshold_operator', c.threshold_operator,
            'alert_frequency', c.alert_frequency_minutes,
            'metric_timestamp', m.metric_timestamp
        )
    FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS m
    JOIN WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_CONFIG c
        ON m.metric_name = c.metric_name
    WHERE m.metric_timestamp >= DATEADD('hour', -1, CURRENT_TIMESTAMP())
      AND c.metric_name = 'AVG_RESPONSE_TIME_MS'
      AND c.alert_enabled = TRUE
      AND (
          (c.threshold_operator = 'GT' AND m.metric_value > c.threshold_value) OR
          (c.threshold_operator = 'GTE' AND m.metric_value >= c.threshold_value) OR
          (c.threshold_operator = 'LT' AND m.metric_value < c.threshold_value) OR
          (c.threshold_operator = 'LTE' AND m.metric_value <= c.threshold_value)
      )
      AND NOT EXISTS (
          SELECT 1 FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS a
          WHERE a.metric_name = m.metric_name
            AND a.warehouse_name = m.warehouse_name
            AND a.model_type = m.model_type
            AND a.alert_timestamp >= DATEADD('minute', -c.alert_frequency_minutes, CURRENT_TIMESTAMP())
            AND a.acknowledged = FALSE
      );
    
    -- Check success rate thresholds
    INSERT INTO WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS (
        alert_id, metric_name, alert_type, alert_severity, alert_message,
        metric_value, threshold_value, warehouse_name, model_type, alert_metadata
    )
    SELECT 
        'ALERT_' || TO_CHAR(CURRENT_TIMESTAMP(), 'YYYYMMDD_HH24MISS') || '_' || 
        TO_CHAR(UNIFORM(1, 9999, RANDOM()), '0000'),
        'SUCCESS_RATE_PERCENT',
        'THRESHOLD_BREACH',
        CASE 
            WHEN m.metric_value < 80 THEN 'CRITICAL'
            WHEN m.metric_value < 90 THEN 'HIGH'
            WHEN m.metric_value < 95 THEN 'MEDIUM'
            ELSE 'LOW'
        END,
        'Success rate threshold breached: ' || m.metric_value || '% < ' || c.threshold_value || '%',
        m.metric_value,
        c.threshold_value,
        m.warehouse_name,
        m.model_type,
        OBJECT_CONSTRUCT(
            'threshold_operator', c.threshold_operator,
            'alert_frequency', c.alert_frequency_minutes,
            'metric_timestamp', m.metric_timestamp
        )
    FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS m
    JOIN WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_CONFIG c
        ON m.metric_name = c.metric_name
    WHERE m.metric_timestamp >= DATEADD('hour', -1, CURRENT_TIMESTAMP())
      AND c.metric_name = 'SUCCESS_RATE_PERCENT'
      AND c.alert_enabled = TRUE
      AND (
          (c.threshold_operator = 'LT' AND m.metric_value < c.threshold_value) OR
          (c.threshold_operator = 'LTE' AND m.metric_value <= c.threshold_value)
      )
      AND NOT EXISTS (
          SELECT 1 FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS a
          WHERE a.metric_name = m.metric_name
            AND a.warehouse_name = m.warehouse_name
            AND a.model_type = m.model_type
            AND a.alert_timestamp >= DATEADD('minute', -c.alert_frequency_minutes, CURRENT_TIMESTAMP())
            AND a.acknowledged = FALSE
      );
    
    alert_count := (SELECT COUNT(*) FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS 
                    WHERE alert_timestamp >= DATEADD('minute', -5, CURRENT_TIMESTAMP()));
    
    result := 'Threshold checking completed. New alerts generated: ' || alert_count;
    
    RETURN result;
END;
$$;

-- =====================================================
-- 8. INITIAL CONFIGURATION
-- =====================================================

-- Insert default monitoring configurations
INSERT INTO WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_CONFIG (
    config_id, metric_name, metric_type, threshold_value, threshold_operator,
    alert_enabled, alert_frequency_minutes, notification_channels
) VALUES
('CONFIG_001', 'AVG_RESPONSE_TIME_MS', 'PERFORMANCE', 5000, 'GT', TRUE, 60, ARRAY_CONSTRUCT('email', 'slack')),
('CONFIG_002', 'SUCCESS_RATE_PERCENT', 'AVAILABILITY', 95, 'LT', TRUE, 30, ARRAY_CONSTRUCT('email', 'slack', 'pagerduty')),
('CONFIG_003', 'PREDICTION_VOLUME', 'PERFORMANCE', 1000, 'GT', TRUE, 120, ARRAY_CONSTRUCT('email'));

-- Insert default model serving configurations
INSERT INTO WAREHOUSE_FORECAST_PROD.CONFIG.MODEL_SERVING_CONFIG (
    config_id, warehouse_name, model_type, model_name, serving_endpoint,
    prediction_horizon, confidence_level, max_prediction_days
) VALUES
('SERVING_001', 'COMPUTE_WH', 'STACKING_ENSEMBLE', 'STACKING_ENSEMBLE_COMPUTE_WH', 'https://api.snowflake.com/forecast', 30, 0.95, 365),
('SERVING_002', 'ANALYTICS_WH', 'XGBOOST', 'XGBOOST_ANALYTICS_WH', 'https://api.snowflake.com/forecast', 30, 0.95, 365),
('SERVING_003', 'ETL_WH', 'PROPHET', 'PROPHET_ETL_WH', 'https://api.snowflake.com/forecast', 30, 0.95, 365);

-- =====================================================
-- 9. EXECUTION INSTRUCTIONS
-- =====================================================

-- To set up production infrastructure:
-- 1. Execute this script to create production database and schemas
-- 2. Set up model serving configurations:
--    SELECT * FROM WAREHOUSE_FORECAST_PROD.CONFIG.MODEL_SERVING_CONFIG;
-- 3. Test model serving:
--    CALL WAREHOUSE_FORECAST_PROD.SERVING.serve_predictions('COMPUTE_WH', 'STACKING_ENSEMBLE', 30);
-- 4. Set up monitoring:
--    CALL WAREHOUSE_FORECAST_PROD.MONITORING.collect_serving_metrics();
--    CALL WAREHOUSE_FORECAST_PROD.MONITORING.check_thresholds();
-- 5. View serving requests and responses:
--    SELECT * FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS ORDER BY request_timestamp DESC;
--    SELECT * FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES ORDER BY created_at DESC;
-- 6. View monitoring metrics and alerts:
--    SELECT * FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS ORDER BY metric_timestamp DESC;
--    SELECT * FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS ORDER BY alert_timestamp DESC;

-- =====================================================
-- END OF PRODUCTION INFRASTRUCTURE
-- =====================================================
