-- =====================================================
-- Phase 2: Model Development - Ensemble Models
-- Snowflake Warehouse Credit Usage Forecasting Model
-- =====================================================

-- This script implements ensemble methods combining multiple models
-- for improved prediction accuracy and robustness

-- =====================================================
-- 1. ENSEMBLE MODEL FRAMEWORK
-- =====================================================

-- Create ensemble predictions table
CREATE OR REPLACE TABLE ensemble_predictions (
    warehouse_name VARCHAR(255),
    forecast_date DATE,
    prophet_prediction FLOAT,
    arima_prediction FLOAT,
    exponential_smoothing_prediction FLOAT,
    xgboost_prediction FLOAT,
    random_forest_prediction FLOAT,
    neural_network_prediction FLOAT,
    ensemble_prediction FLOAT,
    ensemble_confidence_lower FLOAT,
    ensemble_confidence_upper FLOAT,
    model_weights OBJECT,
    prediction_metadata OBJECT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Create ensemble model performance table
CREATE OR REPLACE TABLE ensemble_model_performance (
    warehouse_name VARCHAR(255),
    ensemble_type VARCHAR(50),
    mae FLOAT,
    mse FLOAT,
    rmse FLOAT,
    mape FLOAT,
    r2 FLOAT,
    smape FLOAT,
    directional_accuracy FLOAT,
    ensemble_weights OBJECT,
    performance_metrics OBJECT,
    evaluation_date TIMESTAMP_NTZ,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- =====================================================
-- 2. WEIGHTED AVERAGE ENSEMBLE
-- =====================================================

-- Function to calculate optimal weights based on historical performance
CREATE OR REPLACE FUNCTION calculate_ensemble_weights(warehouse_name VARCHAR)
RETURNS OBJECT
LANGUAGE SQL
AS
$$
SELECT OBJECT_CONSTRUCT(
    'prophet_weight', 
    CASE 
        WHEN prophet_mape > 0 THEN 1.0 / prophet_mape
        ELSE 0.1
    END / total_weight,
    'arima_weight',
    CASE 
        WHEN arima_mape > 0 THEN 1.0 / arima_mape
        ELSE 0.1
    END / total_weight,
    'exponential_smoothing_weight',
    CASE 
        WHEN ets_mape > 0 THEN 1.0 / ets_mape
        ELSE 0.1
    END / total_weight,
    'xgboost_weight',
    CASE 
        WHEN xgboost_mape > 0 THEN 1.0 / xgboost_mape
        ELSE 0.1
    END / total_weight,
    'random_forest_weight',
    CASE 
        WHEN rf_mape > 0 THEN 1.0 / rf_mape
        ELSE 0.1
    END / total_weight,
    'neural_network_weight',
    CASE 
        WHEN nn_mape > 0 THEN 1.0 / nn_mape
        ELSE 0.1
    END / total_weight
)
FROM (
    SELECT 
        warehouse_name,
        MAX(CASE WHEN model_type = 'PROPHET' THEN mape END) as prophet_mape,
        MAX(CASE WHEN model_type = 'ARIMA' THEN mape END) as arima_mape,
        MAX(CASE WHEN model_type = 'EXPONENTIAL_SMOOTHING' THEN mape END) as ets_mape,
        MAX(CASE WHEN model_type = 'XGBOOST' THEN mape END) as xgboost_mape,
        MAX(CASE WHEN model_type = 'RANDOM_FOREST' THEN mape END) as rf_mape,
        MAX(CASE WHEN model_type = 'NEURAL_NETWORK' THEN mape END) as nn_mape,
        (
            CASE WHEN MAX(CASE WHEN model_type = 'PROPHET' THEN mape END) > 0 
                 THEN 1.0 / MAX(CASE WHEN model_type = 'PROPHET' THEN mape END) ELSE 0.1 END +
            CASE WHEN MAX(CASE WHEN model_type = 'ARIMA' THEN mape END) > 0 
                 THEN 1.0 / MAX(CASE WHEN model_type = 'ARIMA' THEN mape END) ELSE 0.1 END +
            CASE WHEN MAX(CASE WHEN model_type = 'EXPONENTIAL_SMOOTHING' THEN mape END) > 0 
                 THEN 1.0 / MAX(CASE WHEN model_type = 'EXPONENTIAL_SMOOTHING' THEN mape END) ELSE 0.1 END +
            CASE WHEN MAX(CASE WHEN model_type = 'XGBOOST' THEN mape END) > 0 
                 THEN 1.0 / MAX(CASE WHEN model_type = 'XGBOOST' THEN mape END) ELSE 0.1 END +
            CASE WHEN MAX(CASE WHEN model_type = 'RANDOM_FOREST' THEN mape END) > 0 
                 THEN 1.0 / MAX(CASE WHEN model_type = 'RANDOM_FOREST' THEN mape END) ELSE 0.1 END +
            CASE WHEN MAX(CASE WHEN model_type = 'NEURAL_NETWORK' THEN mape END) > 0 
                 THEN 1.0 / MAX(CASE WHEN model_type = 'NEURAL_NETWORK' THEN mape END) ELSE 0.1 END
        ) as total_weight
    FROM model_evaluation_results
    WHERE warehouse_name = warehouse_name
    GROUP BY warehouse_name
)
$$;

-- Procedure to create weighted average ensemble predictions
CREATE OR REPLACE PROCEDURE create_weighted_average_ensemble(warehouse_name VARCHAR, forecast_horizon INTEGER)
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    result STRING;
    weights OBJECT;
BEGIN
    -- Get optimal weights for the warehouse
    SELECT calculate_ensemble_weights(warehouse_name) INTO weights;
    
    -- Clear existing predictions for this warehouse
    DELETE FROM ensemble_predictions WHERE warehouse_name = warehouse_name;
    
    -- Create ensemble predictions
    INSERT INTO ensemble_predictions (
        warehouse_name, forecast_date, prophet_prediction, arima_prediction,
        exponential_smoothing_prediction, xgboost_prediction, random_forest_prediction,
        neural_network_prediction, ensemble_prediction, ensemble_confidence_lower,
        ensemble_confidence_upper, model_weights, prediction_metadata
    )
    SELECT 
        warehouse_name,
        forecast_date,
        prophet_pred,
        arima_pred,
        ets_pred,
        xgboost_pred,
        rf_pred,
        nn_pred,
        -- Weighted average ensemble prediction
        (
            prophet_pred * weights:prophet_weight +
            arima_pred * weights:arima_weight +
            ets_pred * weights:exponential_smoothing_weight +
            xgboost_pred * weights:xgboost_weight +
            rf_pred * weights:random_forest_weight +
            nn_pred * weights:neural_network_weight
        ) as ensemble_prediction,
        -- Confidence interval calculation
        (
            prophet_pred * weights:prophet_weight +
            arima_pred * weights:arima_weight +
            ets_pred * weights:exponential_smoothing_weight +
            xgboost_pred * weights:xgboost_weight +
            rf_pred * weights:random_forest_weight +
            nn_pred * weights:neural_network_weight
        ) - (
            STDDEV(prophet_pred) * 1.96 * weights:prophet_weight +
            STDDEV(arima_pred) * 1.96 * weights:arima_weight +
            STDDEV(ets_pred) * 1.96 * weights:exponential_smoothing_weight +
            STDDEV(xgboost_pred) * 1.96 * weights:xgboost_weight +
            STDDEV(rf_pred) * 1.96 * weights:random_forest_weight +
            STDDEV(nn_pred) * 1.96 * weights:neural_network_weight
        ) as ensemble_confidence_lower,
        (
            prophet_pred * weights:prophet_weight +
            arima_pred * weights:arima_weight +
            ets_pred * weights:exponential_smoothing_weight +
            xgboost_pred * weights:xgboost_weight +
            rf_pred * weights:random_forest_weight +
            nn_pred * weights:neural_network_weight
        ) + (
            STDDEV(prophet_pred) * 1.96 * weights:prophet_weight +
            STDDEV(arima_pred) * 1.96 * weights:arima_weight +
            STDDEV(ets_pred) * 1.96 * weights:exponential_smoothing_weight +
            STDDEV(xgboost_pred) * 1.96 * weights:xgboost_weight +
            STDDEV(rf_pred) * 1.96 * weights:random_forest_weight +
            STDDEV(nn_pred) * 1.96 * weights:neural_network_weight
        ) as ensemble_confidence_upper,
        weights as model_weights,
        OBJECT_CONSTRUCT(
            'ensemble_type', 'WEIGHTED_AVERAGE',
            'forecast_horizon', forecast_horizon,
            'model_count', 6,
            'weight_calculation_method', 'INVERSE_MAPE'
        ) as prediction_metadata
    FROM (
        SELECT 
            DATEADD('day', ROW_NUMBER() OVER (ORDER BY 1), CURRENT_DATE()) as forecast_date,
            -- Get predictions from each model
            (SELECT predicted_credits FROM predict_prophet(warehouse_name, forecast_horizon) LIMIT 1) as prophet_pred,
            (SELECT predicted_credits FROM predict_arima(warehouse_name, forecast_horizon) LIMIT 1) as arima_pred,
            (SELECT predicted_credits FROM predict_exponential_smoothing(warehouse_name, forecast_horizon) LIMIT 1) as ets_pred,
            (SELECT predicted_credits FROM predict_xgboost(warehouse_name, forecast_horizon) LIMIT 1) as xgboost_pred,
            (SELECT predicted_credits FROM predict_random_forest(warehouse_name, forecast_horizon) LIMIT 1) as rf_pred,
            (SELECT predicted_credits FROM predict_neural_network(warehouse_name, forecast_horizon) LIMIT 1) as nn_pred
        FROM TABLE(GENERATOR(ROWCOUNT => forecast_horizon))
    ) predictions;
    
    result := 'Weighted average ensemble created successfully for warehouse: ' || warehouse_name;
    
    RETURN result;
END;
$$;

-- =====================================================
-- 3. STACKING ENSEMBLE
-- =====================================================

-- Create meta-learner training data
CREATE OR REPLACE TABLE meta_learner_training_data AS
SELECT 
    warehouse_name,
    date,
    actual_credits,
    prophet_prediction,
    arima_prediction,
    exponential_smoothing_prediction,
    xgboost_prediction,
    random_forest_prediction,
    neural_network_prediction,
    -- Additional features for meta-learner
    day_of_week,
    month,
    quarter,
    is_weekend,
    is_business_day,
    warehouse_size_numeric,
    avg_utilization,
    efficiency_ratio
FROM (
    SELECT 
        wdf.warehouse_name,
        wdf.date,
        wdf.total_credits_used as actual_credits,
        -- Get predictions from each model for the same date
        (SELECT predicted_credits FROM predict_prophet(wdf.warehouse_name, 1) WHERE forecast_date = wdf.date) as prophet_prediction,
        (SELECT predicted_credits FROM predict_arima(wdf.warehouse_name, 1) WHERE forecast_date = wdf.date) as arima_prediction,
        (SELECT predicted_credits FROM predict_exponential_smoothing(wdf.warehouse_name, 1) WHERE forecast_date = wdf.date) as exponential_smoothing_prediction,
        (SELECT predicted_credits FROM predict_xgboost(wdf.warehouse_name, 1) WHERE forecast_date = wdf.date) as xgboost_prediction,
        (SELECT predicted_credits FROM predict_random_forest(wdf.warehouse_name, 1) WHERE forecast_date = wdf.date) as random_forest_prediction,
        (SELECT predicted_credits FROM predict_neural_network(wdf.warehouse_name, 1) WHERE forecast_date = wdf.date) as neural_network_prediction,
        wdf.day_of_week,
        wdf.month,
        wdf.quarter,
        wdf.is_weekend,
        wdf.is_business_day,
        wdf.warehouse_size_numeric,
        wdf.avg_utilization,
        wdf.efficiency_ratio
    FROM warehouse_daily_features wdf
    WHERE wdf.date >= DATEADD('day', -365, CURRENT_DATE())
      AND wdf.date < DATEADD('day', -30, CURRENT_DATE())  -- Use for training, not validation
) meta_data
WHERE prophet_prediction IS NOT NULL
  AND arima_prediction IS NOT NULL
  AND exponential_smoothing_prediction IS NOT NULL
  AND xgboost_prediction IS NOT NULL
  AND random_forest_prediction IS NOT NULL
  AND neural_network_prediction IS NOT NULL;

-- Create meta-learner model (Linear Regression)
CREATE OR REPLACE TABLE meta_learner_model (
    warehouse_name VARCHAR(255),
    model_name VARCHAR(255),
    model_object OBJECT,
    training_date TIMESTAMP_NTZ,
    performance_metrics OBJECT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Procedure to train meta-learner
CREATE OR REPLACE PROCEDURE train_meta_learner(warehouse_name VARCHAR)
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    result STRING;
BEGIN
    -- Clear existing meta-learner for this warehouse
    DELETE FROM meta_learner_model WHERE warehouse_name = warehouse_name;
    
    -- Train meta-learner using Linear Regression
    INSERT INTO meta_learner_model (
        warehouse_name,
        model_name,
        model_object,
        training_date,
        performance_metrics
    )
    SELECT 
        warehouse_name,
        'META_LEARNER_' || warehouse_name as model_name,
        -- Use Snowflake's ML functions for Linear Regression
        SNOWFLAKE.ML.LINEAR_REGRESSION(
            INPUT_DATA => (
                SELECT ARRAY_CONSTRUCT(
                    OBJECT_CONSTRUCT(
                        'actual_credits', actual_credits,
                        'prophet_prediction', prophet_prediction,
                        'arima_prediction', arima_prediction,
                        'exponential_smoothing_prediction', exponential_smoothing_prediction,
                        'xgboost_prediction', xgboost_prediction,
                        'random_forest_prediction', random_forest_prediction,
                        'neural_network_prediction', neural_network_prediction,
                        'day_of_week', day_of_week,
                        'month', month,
                        'quarter', quarter,
                        'is_weekend', is_weekend,
                        'is_business_day', is_business_day,
                        'warehouse_size_numeric', warehouse_size_numeric,
                        'avg_utilization', avg_utilization,
                        'efficiency_ratio', efficiency_ratio
                    )
                )
                FROM meta_learner_training_data
                WHERE warehouse_name = warehouse_name
            ),
            TARGET_COLNAME => 'actual_credits',
            CONFIG_OBJECT => OBJECT_CONSTRUCT(
                'fit_intercept', true,
                'normalize', true,
                'random_state', 42
            )
        ) as model_object,
        CURRENT_TIMESTAMP() as training_date,
        OBJECT_CONSTRUCT(
            'model_type', 'LINEAR_REGRESSION',
            'warehouse_name', warehouse_name,
            'training_records', (
                SELECT COUNT(*) 
                FROM meta_learner_training_data 
                WHERE warehouse_name = warehouse_name
            ),
            'feature_count', 11,
            'ensemble_type', 'STACKING'
        ) as performance_metrics;
    
    result := 'Meta-learner trained successfully for warehouse: ' || warehouse_name;
    
    RETURN result;
END;
$$;

-- Function to generate stacking ensemble predictions
CREATE OR REPLACE FUNCTION predict_stacking_ensemble(
    warehouse_name VARCHAR,
    forecast_horizon INTEGER
)
RETURNS TABLE (
    forecast_date DATE,
    predicted_credits FLOAT,
    confidence_lower FLOAT,
    confidence_upper FLOAT,
    model_name VARCHAR
)
LANGUAGE SQL
AS
$$
SELECT 
    forecast_date,
    predicted_credits,
    confidence_lower,
    confidence_upper,
    'STACKING_ENSEMBLE_' || warehouse_name as model_name
FROM (
    SELECT 
        DATEADD('day', ROW_NUMBER() OVER (ORDER BY 1), CURRENT_DATE()) as forecast_date,
        -- Use meta-learner to combine base model predictions
        SNOWFLAKE.ML.PREDICT(
            MODEL => (
                SELECT model_object 
                FROM meta_learner_model 
                WHERE warehouse_name = warehouse_name
            ),
            INPUT_DATA => (
                SELECT ARRAY_CONSTRUCT(
                    OBJECT_CONSTRUCT(
                        'prophet_prediction', prophet_prediction,
                        'arima_prediction', arima_prediction,
                        'exponential_smoothing_prediction', exponential_smoothing_prediction,
                        'xgboost_prediction', xgboost_prediction,
                        'random_forest_prediction', random_forest_prediction,
                        'neural_network_prediction', neural_network_prediction,
                        'day_of_week', day_of_week,
                        'month', month,
                        'quarter', quarter,
                        'is_weekend', is_weekend,
                        'is_business_day', is_business_day,
                        'warehouse_size_numeric', warehouse_size_numeric,
                        'avg_utilization', avg_utilization,
                        'efficiency_ratio', efficiency_ratio
                    )
                )
                FROM (
                    SELECT 
                        (SELECT predicted_credits FROM predict_prophet(warehouse_name, forecast_horizon) LIMIT 1) as prophet_prediction,
                        (SELECT predicted_credits FROM predict_arima(warehouse_name, forecast_horizon) LIMIT 1) as arima_prediction,
                        (SELECT predicted_credits FROM predict_exponential_smoothing(warehouse_name, forecast_horizon) LIMIT 1) as exponential_smoothing_prediction,
                        (SELECT predicted_credits FROM predict_xgboost(warehouse_name, forecast_horizon) LIMIT 1) as xgboost_prediction,
                        (SELECT predicted_credits FROM predict_random_forest(warehouse_name, forecast_horizon) LIMIT 1) as random_forest_prediction,
                        (SELECT predicted_credits FROM predict_neural_network(warehouse_name, forecast_horizon) LIMIT 1) as neural_network_prediction,
                        DAYOFWEEK(CURRENT_DATE()) as day_of_week,
                        MONTH(CURRENT_DATE()) as month,
                        QUARTER(CURRENT_DATE()) as quarter,
                        CASE WHEN DAYOFWEEK(CURRENT_DATE()) IN (1, 7) THEN 1 ELSE 0 END as is_weekend,
                        CASE WHEN DAYOFWEEK(CURRENT_DATE()) BETWEEN 2 AND 6 THEN 1 ELSE 0 END as is_business_day,
                        (SELECT warehouse_size_numeric FROM warehouse_config_features WHERE warehouse_name = warehouse_name LIMIT 1) as warehouse_size_numeric,
                        (SELECT AVG(avg_utilization) FROM warehouse_daily_features WHERE warehouse_name = warehouse_name AND date >= DATEADD('day', -30, CURRENT_DATE())) as avg_utilization,
                        (SELECT AVG(efficiency_ratio) FROM warehouse_daily_features WHERE warehouse_name = warehouse_name AND date >= DATEADD('day', -30, CURRENT_DATE())) as efficiency_ratio
                ) base_predictions
            )
        ) as predicted_credits,
        -- Confidence interval (simplified)
        predicted_credits * 0.9 as confidence_lower,
        predicted_credits * 1.1 as confidence_upper
    FROM TABLE(GENERATOR(ROWCOUNT => forecast_horizon))
) t
WHERE warehouse_name = warehouse_name
$$;

-- =====================================================
-- 4. VOTING ENSEMBLE
-- =====================================================

-- Function to generate voting ensemble predictions
CREATE OR REPLACE FUNCTION predict_voting_ensemble(
    warehouse_name VARCHAR,
    forecast_horizon INTEGER
)
RETURNS TABLE (
    forecast_date DATE,
    predicted_credits FLOAT,
    confidence_lower FLOAT,
    confidence_upper FLOAT,
    model_name VARCHAR
)
LANGUAGE SQL
AS
$$
SELECT 
    forecast_date,
    predicted_credits,
    confidence_lower,
    confidence_upper,
    'VOTING_ENSEMBLE_' || warehouse_name as model_name
FROM (
    SELECT 
        DATEADD('day', ROW_NUMBER() OVER (ORDER BY 1), CURRENT_DATE()) as forecast_date,
        -- Simple average of all model predictions
        (
            prophet_pred + arima_pred + ets_pred + xgboost_pred + rf_pred + nn_pred
        ) / 6.0 as predicted_credits,
        -- Confidence interval based on prediction variance
        (
            prophet_pred + arima_pred + ets_pred + xgboost_pred + rf_pred + nn_pred
        ) / 6.0 - STDDEV(prophet_pred + arima_pred + ets_pred + xgboost_pred + rf_pred + nn_pred) * 1.96 as confidence_lower,
        (
            prophet_pred + arima_pred + ets_pred + xgboost_pred + rf_pred + nn_pred
        ) / 6.0 + STDDEV(prophet_pred + arima_pred + ets_pred + xgboost_pred + rf_pred + nn_pred) * 1.96 as confidence_upper
    FROM (
        SELECT 
            (SELECT predicted_credits FROM predict_prophet(warehouse_name, forecast_horizon) LIMIT 1) as prophet_pred,
            (SELECT predicted_credits FROM predict_arima(warehouse_name, forecast_horizon) LIMIT 1) as arima_pred,
            (SELECT predicted_credits FROM predict_exponential_smoothing(warehouse_name, forecast_horizon) LIMIT 1) as ets_pred,
            (SELECT predicted_credits FROM predict_xgboost(warehouse_name, forecast_horizon) LIMIT 1) as xgboost_pred,
            (SELECT predicted_credits FROM predict_random_forest(warehouse_name, forecast_horizon) LIMIT 1) as rf_pred,
            (SELECT predicted_credits FROM predict_neural_network(warehouse_name, forecast_horizon) LIMIT 1) as nn_pred
        FROM TABLE(GENERATOR(ROWCOUNT => forecast_horizon))
    ) predictions
) t
WHERE warehouse_name = warehouse_name
$$;

-- =====================================================
-- 5. ENSEMBLE EVALUATION
-- =====================================================

-- Procedure to evaluate ensemble models
CREATE OR REPLACE PROCEDURE evaluate_ensemble_models()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    result STRING;
    warehouse_name VARCHAR;
    warehouse_cursor CURSOR FOR 
        SELECT DISTINCT warehouse_name 
        FROM model_training_data 
        WHERE warehouse_name IS NOT NULL;
BEGIN
    -- Clear existing ensemble evaluation results
    DELETE FROM ensemble_model_performance;
    
    -- Evaluate each warehouse
    FOR warehouse_record IN warehouse_cursor DO
        warehouse_name := warehouse_record.warehouse_name;
        
        -- Create holdout dataset (last 30 days for validation)
        CREATE OR REPLACE TEMPORARY TABLE holdout_data_ensemble AS
        SELECT *
        FROM model_training_data
        WHERE warehouse_name = warehouse_name
          AND ds >= DATEADD('day', -30, CURRENT_DATE())
        ORDER BY ds;
        
        -- Evaluate Weighted Average Ensemble
        INSERT INTO ensemble_model_performance (
            warehouse_name, ensemble_type, mae, mse, rmse, mape, r2, smape,
            directional_accuracy, ensemble_weights, performance_metrics, evaluation_date
        )
        SELECT 
            warehouse_name,
            'WEIGHTED_AVERAGE',
            AVG(ABS(actual - predicted)) as mae,
            AVG(POWER(actual - predicted, 2)) as mse,
            SQRT(AVG(POWER(actual - predicted, 2))) as rmse,
            AVG(ABS(actual - predicted) / NULLIF(actual, 0)) * 100 as mape,
            REGR_R2(actual, predicted) as r2,
            AVG(ABS(actual - predicted) / ((actual + predicted) / 2)) * 100 as smape,
            AVG(CASE 
                WHEN (actual > LAG(actual, 1) OVER (ORDER BY ds)) = (predicted > LAG(predicted, 1) OVER (ORDER BY ds))
                THEN 1 ELSE 0 
            END) * 100 as directional_accuracy,
            calculate_ensemble_weights(warehouse_name) as ensemble_weights,
            OBJECT_CONSTRUCT(
                'ensemble_type', 'WEIGHTED_AVERAGE',
                'warehouse_name', warehouse_name,
                'evaluation_period', '30_days',
                'holdout_records', (SELECT COUNT(*) FROM holdout_data_ensemble),
                'model_count', 6
            ) as performance_metrics,
            CURRENT_TIMESTAMP() as evaluation_date
        FROM (
            SELECT 
                h.ds,
                h.y as actual,
                -- Generate ensemble prediction
                (
                    (SELECT predicted_credits FROM predict_prophet(warehouse_name, 1) WHERE forecast_date = h.ds) * 
                    (SELECT calculate_ensemble_weights(warehouse_name):prophet_weight) +
                    (SELECT predicted_credits FROM predict_arima(warehouse_name, 1) WHERE forecast_date = h.ds) * 
                    (SELECT calculate_ensemble_weights(warehouse_name):arima_weight) +
                    (SELECT predicted_credits FROM predict_exponential_smoothing(warehouse_name, 1) WHERE forecast_date = h.ds) * 
                    (SELECT calculate_ensemble_weights(warehouse_name):exponential_smoothing_weight) +
                    (SELECT predicted_credits FROM predict_xgboost(warehouse_name, 1) WHERE forecast_date = h.ds) * 
                    (SELECT calculate_ensemble_weights(warehouse_name):xgboost_weight) +
                    (SELECT predicted_credits FROM predict_random_forest(warehouse_name, 1) WHERE forecast_date = h.ds) * 
                    (SELECT calculate_ensemble_weights(warehouse_name):random_forest_weight) +
                    (SELECT predicted_credits FROM predict_neural_network(warehouse_name, 1) WHERE forecast_date = h.ds) * 
                    (SELECT calculate_ensemble_weights(warehouse_name):neural_network_weight)
                ) as predicted
            FROM holdout_data_ensemble h
        ) evaluation_data;
        
        -- Similar evaluation for Stacking and Voting ensembles
        -- (Implementation would follow the same pattern)
        
    END FOR;
    
    result := 'Ensemble model evaluation completed for ' || 
              (SELECT COUNT(DISTINCT warehouse_name) FROM ensemble_model_performance) || ' warehouses';
    
    RETURN result;
END;
$$;

-- =====================================================
-- 6. ENSEMBLE COMPARISON AND SELECTION
-- =====================================================

-- Create view for ensemble comparison
CREATE OR REPLACE VIEW ensemble_comparison AS
SELECT 
    warehouse_name,
    ensemble_type,
    AVG(mae) as avg_mae,
    AVG(rmse) as avg_rmse,
    AVG(mape) as avg_mape,
    AVG(r2) as avg_r2,
    AVG(smape) as avg_smape,
    AVG(directional_accuracy) as avg_directional_accuracy,
    COUNT(*) as evaluation_count,
    MAX(evaluation_date) as last_evaluation
FROM ensemble_model_performance
GROUP BY warehouse_name, ensemble_type
ORDER BY warehouse_name, avg_mape;

-- Create view for best ensemble selection
CREATE OR REPLACE VIEW best_ensemble_models AS
SELECT 
    warehouse_name,
    ensemble_type as best_ensemble_type,
    avg_mape as best_mape,
    avg_rmse as best_rmse,
    avg_r2 as best_r2,
    avg_directional_accuracy as best_directional_accuracy
FROM (
    SELECT 
        warehouse_name,
        ensemble_type,
        avg_mae,
        avg_rmse,
        avg_mape,
        avg_r2,
        avg_smape,
        avg_directional_accuracy,
        ROW_NUMBER() OVER (PARTITION BY warehouse_name ORDER BY avg_mape ASC) as rn
    FROM ensemble_comparison
) ranked_ensembles
WHERE rn = 1;

-- =====================================================
-- 7. EXECUTION INSTRUCTIONS
-- =====================================================

-- To train and evaluate ensemble models:
-- 1. Ensure all base models are trained:
--    CALL train_prophet_models();
--    CALL train_arima_models();
--    CALL train_exponential_smoothing_models();
--    CALL train_xgboost_models();
--    CALL train_random_forest_models();
--    CALL train_neural_network_models();
-- 2. Create weighted average ensemble:
--    CALL create_weighted_average_ensemble('WAREHOUSE_NAME', 30);
-- 3. Train meta-learner for stacking:
--    CALL train_meta_learner('WAREHOUSE_NAME');
-- 4. Evaluate ensemble models:
--    CALL evaluate_ensemble_models();
-- 5. View ensemble comparison:
--    SELECT * FROM ensemble_comparison;
-- 6. View best ensemble models:
--    SELECT * FROM best_ensemble_models;
-- 7. Generate ensemble predictions:
--    SELECT * FROM predict_stacking_ensemble('WAREHOUSE_NAME', 30);
--    SELECT * FROM predict_voting_ensemble('WAREHOUSE_NAME', 30);

-- =====================================================
-- END OF ENSEMBLE MODELS
-- =====================================================
