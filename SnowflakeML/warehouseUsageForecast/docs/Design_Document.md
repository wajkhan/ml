# Technical Design Document
## Snowflake Warehouse Credit Usage Forecasting Model

**Version:** 1.0  
**Date:** September 9, 2025  
**Project:** Warehouse Usage Forecast  
**Author:** ML Engineering Team  

---

## 1. Document Overview

This document provides detailed technical specifications for the Snowflake Warehouse Credit Usage Forecasting Model. It complements the Product Requirements Document (PRD) by focusing on system architecture, data flow, technical implementation, and operational considerations.

## 2. System Architecture

### 2.1 High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    Snowflake Data Platform                      │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  │
│  │   Data Sources  │  │  Feature Store  │  │  Model Registry │  │
│  │                 │  │                 │  │                 │  │
│  │ • Account Usage │  │ • Temporal      │  │ • Model         │  │
│  │ • Query History │  │ • Warehouse     │  │   Versioning    │  │
│  │ • Load History  │  │ • Usage         │  │ • Metadata      │  │
│  │ • Events        │  │ • Performance   │  │ • Performance   │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘  │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  │
│  │  Data Pipeline  │  │  ML Pipeline    │  │  Serving Layer  │  │
│  │                 │  │                 │  │                 │  │
│  │ • ETL Processes │  │ • Training      │  │ • REST APIs     │  │
│  │ • Validation    │  │ • Validation    │  │ • Batch Jobs    │  │
│  │ • Quality       │  │ • Deployment    │  │ • Real-time     │  │
│  │ • Monitoring    │  │ • Monitoring    │  │ • Monitoring    │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘  │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  │
│  │   Orchestration │  │   Monitoring    │  │   User Interface│  │
│  │                 │  │                 │  │                 │  │
│  │ • Snowflake     │  │ • Performance   │  │ • Streamlit App │  │
│  │   Tasks         │  │ • Data Quality  │  │ • Interactive   │  │
│  │ • Scheduling    │  │ • Model Drift   │  │   Dashboards    │  │
│  │ • Dependencies  │  │ • Business      │  │ • Reports       │  │
│  │                 │  │                 │  │ • Alerts        │  │
│  │                 │  │                 │  │ • Configuration │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

### 2.2 Component Architecture

#### 2.2.1 Data Layer
- **Source Systems**: Snowflake Account Usage schema
- **Storage**: Snowflake tables with appropriate clustering keys
- **Retention**: 2 years of historical data with automated archival
- **Security**: Role-based access control (RBAC) with data masking

#### 2.2.2 Processing Layer
- **ETL Engine**: Snowflake stored procedures and tasks
- **Feature Engineering**: SQL-based transformations and aggregations
- **Data Validation**: Automated quality checks and anomaly detection
- **Orchestration**: Snowflake task scheduler with dependency management

#### 2.2.3 ML Layer
- **Training Environment**: Snowflake Container Services or Snowpark
- **Model Registry**: Snowflake Model Registry for versioning and metadata
- **Feature Store**: Snowflake Feature Store for feature management
- **Model Serving**: Container Services or Snowpark for inference

#### 2.2.4 Application Layer
- **API Gateway**: RESTful APIs for model predictions
- **User Interface**: Streamlit application in Snowflake for interactive dashboards and reporting
- **Monitoring**: Real-time performance and health monitoring
- **Alerting**: Automated notifications for anomalies and issues

## 3. Data Architecture

### 3.1 Data Model Design

#### 3.1.1 Raw Data Tables
```sql
-- Core credit consumption data
WAREHOUSE_METERING_RAW (
    warehouse_name VARCHAR,
    start_time TIMESTAMP_NTZ,
    end_time TIMESTAMP_NTZ,
    credits_used FLOAT,
    credits_used_compute FLOAT,
    credits_used_cloud_services FLOAT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
)

-- Query execution data
QUERY_HISTORY_RAW (
    query_id VARCHAR,
    warehouse_name VARCHAR,
    start_time TIMESTAMP_NTZ,
    execution_time INTEGER,
    total_elapsed_time INTEGER,
    rows_produced INTEGER,
    bytes_scanned INTEGER,
    query_type VARCHAR,
    warehouse_size VARCHAR,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
)

-- Warehouse load data
WAREHOUSE_LOAD_RAW (
    warehouse_name VARCHAR,
    start_time TIMESTAMP_NTZ,
    end_time TIMESTAMP_NTZ,
    avg_running FLOAT,
    avg_queued_load FLOAT,
    avg_queued_provisioning FLOAT,
    avg_blocked FLOAT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
)
```

#### 3.1.2 Feature Tables
```sql
-- Daily aggregated features
WAREHOUSE_DAILY_FEATURES (
    warehouse_name VARCHAR,
    date DATE,
    total_credits_used FLOAT,
    total_queries INTEGER,
    avg_execution_time FLOAT,
    total_bytes_scanned BIGINT,
    avg_utilization FLOAT,
    peak_usage_hour INTEGER,
    idle_time_percentage FLOAT,
    -- Temporal features
    day_of_week INTEGER,
    month INTEGER,
    quarter INTEGER,
    is_business_day BOOLEAN,
    is_holiday BOOLEAN,
    -- Rolling averages
    credits_7day_avg FLOAT,
    credits_30day_avg FLOAT,
    credits_90day_avg FLOAT,
    -- Trend features
    credits_trend_slope FLOAT,
    credits_trend_acceleration FLOAT,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
)

-- Warehouse configuration features
WAREHOUSE_CONFIG_FEATURES (
    warehouse_name VARCHAR,
    warehouse_size VARCHAR,
    num_clusters INTEGER,
    auto_suspend_timeout INTEGER,
    auto_resume BOOLEAN,
    scaling_policy VARCHAR,
    max_concurrency_level INTEGER,
    statement_timeout INTEGER,
    created_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
)
```

### 3.2 Data Flow Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Account       │    │   Data          │    │   Feature       │
│   Usage Schema  │───▶│   Validation    │───▶│   Engineering   │
│                 │    │   & Cleaning    │    │   Pipeline      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
                                                        │
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Model         │◀───│   Feature       │◀───│   Feature       │
│   Training      │    │   Selection     │    │   Store         │
│   Pipeline      │    │   & Scoring     │    │                 │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Model         │───▶│   Model         │───▶│   Prediction    │
│   Registry      │    │   Serving       │    │   API           │
│                 │    │                 │    │                 │
└─────────────────┘    └─────────────────┘    └─────────────────┘
```

### 3.3 Data Quality Framework

#### 3.3.1 Validation Rules
- **Completeness**: Check for missing values in critical fields
- **Consistency**: Validate data types and value ranges
- **Accuracy**: Cross-reference with known business rules
- **Timeliness**: Ensure data freshness within expected timeframes

#### 3.3.2 Anomaly Detection
- **Statistical Outliers**: Z-score and IQR-based detection
- **Pattern Anomalies**: Time series anomaly detection
- **Business Rule Violations**: Custom validation rules
- **Data Drift**: Monitor distribution changes over time

## 4. Feature Engineering Architecture

### 4.1 Feature Categories

#### 4.1.1 Temporal Features
```sql
-- Time-based features
CREATE OR REPLACE FUNCTION extract_temporal_features(input_date DATE)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'day_of_week', DAYOFWEEK(input_date),
    'month', MONTH(input_date),
    'quarter', QUARTER(input_date),
    'is_business_day', CASE WHEN DAYOFWEEK(input_date) BETWEEN 2 AND 6 THEN TRUE ELSE FALSE END,
    'is_month_end', CASE WHEN input_date = LAST_DAY(input_date) THEN TRUE ELSE FALSE END,
    'is_quarter_end', CASE WHEN input_date = LAST_DAY(input_date) AND MONTH(input_date) IN (3,6,9,12) THEN TRUE ELSE FALSE END
)
$$;
```

#### 4.1.2 Aggregation Features
```sql
-- Rolling window aggregations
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
    'trend_slope', REGR_SLOPE(total_credits_used, DATEDIFF('day', date, target_date))
)
FROM warehouse_daily_features
WHERE warehouse_name = warehouse_name
  AND date BETWEEN DATEADD('day', -window_days, target_date) AND target_date
$$;
```

#### 4.1.3 Performance Features
```sql
-- Warehouse performance metrics
CREATE OR REPLACE FUNCTION calculate_performance_features(
    warehouse_name VARCHAR,
    target_date DATE
)
RETURNS OBJECT
LANGUAGE SQL
AS $$
SELECT OBJECT_CONSTRUCT(
    'efficiency_ratio', AVG(total_credits_used / NULLIF(total_queries, 0)),
    'data_scan_efficiency', AVG(total_bytes_scanned / NULLIF(total_credits_used, 0)),
    'utilization_score', AVG(avg_utilization),
    'peak_usage_intensity', MAX(total_credits_used) / AVG(total_credits_used)
)
FROM warehouse_daily_features
WHERE warehouse_name = warehouse_name
  AND date BETWEEN DATEADD('day', -30, target_date) AND target_date
$$;
```

### 4.2 Feature Store Architecture

#### 4.2.1 Feature Definition
- **Feature Names**: Standardized naming convention
- **Feature Types**: Categorical, numerical, temporal, text
- **Feature Metadata**: Description, data type, validation rules
- **Feature Lineage**: Source tables and transformation logic

#### 4.2.2 Feature Serving
- **Batch Features**: Pre-computed features for training
- **Real-time Features**: On-demand feature computation
- **Feature Caching**: Redis or Snowflake caching for performance
- **Feature Versioning**: Track feature evolution over time

## 5. Model Architecture

### 5.1 Model Selection Framework

#### 5.1.1 Baseline Models
```python
# Time Series Models
baseline_models = {
    'prophet': Prophet(
        yearly_seasonality=True,
        weekly_seasonality=True,
        daily_seasonality=False,
        seasonality_mode='multiplicative'
    ),
    'arima': ARIMA(
        order=(1,1,1),
        seasonal_order=(1,1,1,12)
    ),
    'exponential_smoothing': ExponentialSmoothing(
        trend='add',
        seasonal='add',
        seasonal_periods=12
    )
}
```

#### 5.1.2 Advanced Models
```python
# Machine Learning Models
advanced_models = {
    'xgboost': XGBRegressor(
        n_estimators=1000,
        max_depth=6,
        learning_rate=0.1,
        subsample=0.8,
        colsample_bytree=0.8,
        random_state=42
    ),
    'lightgbm': LGBMRegressor(
        n_estimators=1000,
        max_depth=6,
        learning_rate=0.1,
        subsample=0.8,
        colsample_bytree=0.8,
        random_state=42
    ),
    'random_forest': RandomForestRegressor(
        n_estimators=500,
        max_depth=10,
        min_samples_split=5,
        min_samples_leaf=2,
        random_state=42
    )
}
```

#### 5.1.3 Neural Network Models
```python
# Deep Learning Models
neural_models = {
    'lstm': Sequential([
        LSTM(50, return_sequences=True, input_shape=(sequence_length, n_features)),
        LSTM(50, return_sequences=False),
        Dense(25),
        Dense(1)
    ]),
    'gru': Sequential([
        GRU(50, return_sequences=True, input_shape=(sequence_length, n_features)),
        GRU(50, return_sequences=False),
        Dense(25),
        Dense(1)
    ]),
    'transformer': TransformerEncoder(
        num_layers=4,
        d_model=128,
        num_heads=8,
        dff=512,
        input_vocab_size=vocab_size,
        target_vocab_size=vocab_size
    )
}
```

### 5.2 Ensemble Architecture

#### 5.2.1 Stacking Ensemble
```python
# Stacking ensemble with meta-learner
stacking_ensemble = StackingRegressor(
    estimators=[
        ('prophet', prophet_model),
        ('xgboost', xgb_model),
        ('lstm', lstm_model)
    ],
    final_estimator=LinearRegression(),
    cv=5,
    n_jobs=-1
)
```

#### 5.2.2 Voting Ensemble
```python
# Voting ensemble with weighted predictions
voting_ensemble = VotingRegressor(
    estimators=[
        ('prophet', prophet_model, 0.3),
        ('xgboost', xgb_model, 0.4),
        ('lstm', lstm_model, 0.3)
    ],
    weights=[0.3, 0.4, 0.3]
)
```

### 5.3 Model Training Pipeline

#### 5.3.1 Training Workflow
```
Data Preparation → Feature Engineering → Model Training → Validation → Model Registry
       ↓                    ↓                ↓              ↓            ↓
   Raw Data → Feature Store → Training Set → Validation Set → Model Artifacts
```

#### 5.3.2 Cross-Validation Strategy
```python
# Time series cross-validation
def time_series_cv(data, n_splits=5):
    tscv = TimeSeriesSplit(n_splits=n_splits)
    for train_idx, val_idx in tscv.split(data):
        train_data = data.iloc[train_idx]
        val_data = data.iloc[val_idx]
        yield train_data, val_data
```

## 6. Model Serving Architecture

### 6.1 Serving Patterns

#### 6.1.1 Batch Serving
- **Schedule**: Daily batch predictions
- **Output**: Monthly forecasts for next 12 months
- **Storage**: Snowflake tables for historical predictions
- **Format**: Structured data with confidence intervals

#### 6.1.2 Real-time Serving
- **Trigger**: On-demand prediction requests
- **Latency**: < 5 seconds response time
- **API**: RESTful endpoints with authentication
- **Caching**: Redis cache for frequently requested predictions

### 6.2 Model Registry Integration

#### 6.2.1 Model Versioning
```python
# Model registry operations
model_registry = {
    'model_name': 'warehouse_credit_forecast',
    'version': '1.0.0',
    'stage': 'production',
    'metadata': {
        'training_date': '2025-09-09',
        'performance_metrics': {
            'mape': 0.12,
            'mae': 45.6,
            'rmse': 67.8
        },
        'feature_importance': feature_importance_dict,
        'data_schema': feature_schema
    }
}
```

#### 6.2.2 Model Deployment
```python
# Deployment pipeline
deployment_pipeline = {
    'staging': {
        'validation_tests': ['accuracy', 'latency', 'throughput'],
        'approval_required': True,
        'rollback_strategy': 'automatic'
    },
    'production': {
        'traffic_percentage': 100,
        'monitoring': 'continuous',
        'alerting': 'enabled'
    }
}
```

## 7. Monitoring and Observability

### 7.1 Model Performance Monitoring

#### 7.1.1 Key Metrics
- **Prediction Accuracy**: MAPE, MAE, RMSE
- **Prediction Latency**: P50, P95, P99 response times
- **Throughput**: Predictions per second
- **Availability**: Uptime percentage

#### 7.1.2 Alerting Rules
```yaml
alerts:
  accuracy_degradation:
    condition: "mape > 0.20"
    severity: "critical"
    action: "notify_team"
  
  latency_spike:
    condition: "p95_latency > 10s"
    severity: "warning"
    action: "scale_resources"
  
  model_drift:
    condition: "drift_score > 0.15"
    severity: "critical"
    action: "trigger_retraining"
```

### 7.2 Data Quality Monitoring

#### 7.2.1 Data Drift Detection
```python
# Statistical drift detection
def detect_data_drift(reference_data, current_data, threshold=0.05):
    drift_metrics = {
        'ks_statistic': ks_2samp(reference_data, current_data).statistic,
        'wasserstein_distance': wasserstein_distance(reference_data, current_data),
        'jensen_shannon_divergence': jensenshannon(reference_data, current_data)
    }
    
    drift_detected = any(metric > threshold for metric in drift_metrics.values())
    return drift_detected, drift_metrics
```

#### 7.2.2 Feature Importance Monitoring
```python
# Feature importance tracking
def track_feature_importance(model, feature_names):
    importance_scores = model.feature_importances_
    importance_df = pd.DataFrame({
        'feature': feature_names,
        'importance': importance_scores
    }).sort_values('importance', ascending=False)
    
    return importance_df
```

## 8. Streamlit User Interface Architecture

### 8.1 Streamlit Application Overview

The user interface for the Warehouse Credit Usage Forecasting Model will be implemented as a native Streamlit application within Snowflake. This approach provides seamless integration with Snowflake's data platform, leveraging native authentication, data access, and compute resources.

#### 8.1.1 Application Architecture
```
┌─────────────────────────────────────────────────────────────────┐
│                    Streamlit Application                        │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  │
│  │   Authentication│  │   Data Access   │  │   Model Access  │  │
│  │                 │  │                 │  │                 │  │
│  │ • Snowflake     │  │ • Direct SQL    │  │ • Model         │  │
│  │   SSO           │  │   Queries       │  │   Registry      │  │
│  │ • Role-based    │  │ • Feature Store │  │ • Predictions   │  │
│  │   Access        │  │ • Real-time     │  │ • Batch Jobs    │  │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘  │
├─────────────────────────────────────────────────────────────────┤
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  │
│  │   Dashboard     │  │   Forecasting   │  │   Analytics     │  │
│  │   Views         │  │   Interface     │  │   & Reports     │  │
│  │                 │  │                 │  │                 │  │
│  │ • Overview      │  │ • Model         │  │ • Performance   │  │
│  │ • Historical    │  │   Selection     │  │   Metrics       │  │
│  │ • Real-time     │  │ • Parameter     │  │ • Cost Analysis │  │
│  │ • Alerts        │  │   Tuning        │  │ • Trend Analysis│  │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

### 8.2 Application Components

#### 8.2.1 Main Navigation Structure
The Streamlit application will feature a multi-page structure with the following main sections:

- **🏠 Dashboard**: Main dashboard with key metrics and overview
- **🔮 Forecasting**: Model predictions and scenario planning tools
- **📊 Analytics**: Performance metrics and cost analysis
- **⚙️ Configuration**: Model settings and user preferences

#### 8.2.2 Dashboard Components

##### Main Dashboard Features
- **Key Metrics Display**: Current month credits, predicted next month, model accuracy, cost savings
- **Interactive Charts**: Usage trends, forecast visualizations, warehouse comparisons
- **Real-time Alerts**: System notifications and performance warnings
- **Quick Actions**: Export data, generate reports, refresh predictions

##### Forecasting Interface
- **Model Selection**: Choose between ensemble, Prophet, XGBoost, LSTM, or ARIMA models
- **Time Horizon Control**: Adjustable forecast period (1-12 months)
- **Warehouse Selection**: Multi-select warehouse filtering
- **Scenario Planning**: What-if analysis tools for different business scenarios

### 8.3 Data Integration

#### 8.3.1 Direct Snowflake Integration
- **Native Connection**: Direct connection to Snowflake using `st.connection()`
- **Real-time Queries**: Live data access with configurable caching
- **Feature Store Access**: Direct integration with Snowflake Feature Store
- **Model Registry Integration**: Access to model predictions and metadata

#### 8.3.2 Performance Optimization
- **Intelligent Caching**: Multi-level caching strategy with TTL-based expiration
- **Lazy Loading**: Progressive data loading for large datasets
- **Query Optimization**: Efficient SQL queries with proper indexing
- **Connection Pooling**: Optimized database connections

### 8.4 User Experience Features

#### 8.4.1 Responsive Design
- **Adaptive Layout**: Responsive design for different screen sizes
- **Sidebar Navigation**: Collapsible sidebar with quick filters
- **Mobile Optimization**: Touch-friendly interface for mobile devices
- **Accessibility**: WCAG compliance for accessibility standards

#### 8.4.2 Interactive Components
- **Dynamic Filtering**: Real-time filtering and search capabilities
- **Interactive Charts**: Zoom, pan, and drill-down functionality
- **Export Options**: Excel, PDF, and CSV export capabilities
- **Shareable Links**: Generate shareable URLs for specific views

### 8.5 Security and Access Control

#### 8.5.1 Role-based Access
- **Snowflake Integration**: Leverage existing Snowflake role-based access control
- **Permission Levels**: Different access levels for admins, analysts, and viewers
- **Data Masking**: Sensitive data masking based on user roles
- **Audit Logging**: Comprehensive user interaction logging

#### 8.5.2 Data Security
- **Encrypted Connections**: TLS encryption for all data transmission
- **Session Management**: Secure session handling and timeout
- **Input Validation**: Sanitized user inputs and SQL injection prevention
- **Compliance**: SOC 2, GDPR, and HIPAA compliance features

### 8.6 Deployment Architecture

#### 8.6.1 Streamlit in Snowflake Setup
- **Native Deployment**: Deploy directly within Snowflake environment
- **Container Services**: Utilize Snowflake Container Services for scalability
- **Auto-scaling**: Automatic scaling based on user demand
- **High Availability**: Multi-region deployment for redundancy

#### 8.6.2 Configuration Management
- **Environment Variables**: Secure configuration management
- **Feature Flags**: Toggle features for different environments
- **Version Control**: Git-based deployment and rollback capabilities
- **Monitoring**: Application performance and error monitoring

## 9. Security and Compliance

### 9.1 Data Security

#### 9.1.1 Access Control
- **Authentication**: Snowflake native authentication
- **Authorization**: Role-based access control (RBAC)
- **Data Masking**: Sensitive data protection
- **Audit Logging**: Comprehensive access logging

#### 9.1.2 Data Encryption
- **At Rest**: Snowflake automatic encryption
- **In Transit**: TLS 1.2+ for all communications
- **Key Management**: Snowflake key management service
- **Compliance**: SOC 2, GDPR, HIPAA compliance

### 9.2 Model Security

#### 9.2.1 Model Protection
- **Model Encryption**: Encrypted model artifacts
- **Access Control**: Restricted model access
- **Version Control**: Secure model versioning
- **Audit Trail**: Model access and usage logging

#### 9.2.2 API Security
- **Authentication**: API key or OAuth 2.0
- **Rate Limiting**: Request throttling
- **Input Validation**: Sanitized inputs
- **Error Handling**: Secure error messages

## 10. Scalability and Performance

### 10.1 Horizontal Scaling

#### 10.1.1 Data Processing
- **Partitioning**: Time-based table partitioning
- **Clustering**: Warehouse-based clustering keys
- **Parallel Processing**: Multi-threaded ETL operations
- **Resource Scaling**: Dynamic compute scaling

#### 10.1.2 Model Serving
- **Load Balancing**: Multiple model instances
- **Auto-scaling**: Dynamic instance scaling
- **Caching**: Distributed caching layer
- **CDN**: Content delivery network for static assets

### 10.2 Performance Optimization

#### 10.2.1 Query Optimization
```sql
-- Optimized feature extraction query
CREATE OR REPLACE VIEW warehouse_daily_features_optimized AS
SELECT 
    warehouse_name,
    date,
    total_credits_used,
    -- Pre-computed aggregations
    AVG(total_credits_used) OVER (
        PARTITION BY warehouse_name 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS credits_7day_avg,
    -- Efficient window functions
    LAG(total_credits_used, 1) OVER (
        PARTITION BY warehouse_name 
        ORDER BY date
    ) AS credits_prev_day
FROM warehouse_daily_features
WHERE date >= DATEADD('day', -365, CURRENT_DATE())
```

#### 10.2.2 Model Optimization
- **Feature Selection**: Automated feature importance
- **Hyperparameter Tuning**: Bayesian optimization
- **Model Compression**: Quantization and pruning
- **Batch Processing**: Efficient batch predictions

## 11. Disaster Recovery and Business Continuity

### 11.1 Backup and Recovery

#### 11.1.1 Data Backup
- **Automated Backups**: Daily incremental backups
- **Cross-Region Replication**: Multi-region data replication
- **Point-in-Time Recovery**: 7-day recovery window
- **Backup Validation**: Regular backup integrity checks

#### 11.1.2 Model Backup
- **Model Artifacts**: Versioned model storage
- **Configuration**: Environment configuration backup
- **Dependencies**: Dependency version tracking
- **Documentation**: Complete system documentation

### 11.2 High Availability

#### 11.2.1 System Redundancy
- **Multi-AZ Deployment**: Multi-availability zone setup
- **Load Balancing**: Health check-based routing
- **Failover**: Automatic failover mechanisms
- **Circuit Breakers**: Fault tolerance patterns

#### 11.2.2 Recovery Procedures
- **RTO**: Recovery Time Objective < 4 hours
- **RPO**: Recovery Point Objective < 1 hour
- **Runbooks**: Detailed recovery procedures
- **Testing**: Regular disaster recovery drills

## 12. Cost Optimization

### 12.1 Resource Optimization

#### 12.1.1 Compute Optimization
- **Right-sizing**: Appropriate warehouse sizes
- **Auto-suspend**: Automatic warehouse suspension
- **Scheduling**: Optimized processing schedules
- **Caching**: Intelligent data caching

#### 12.1.2 Storage Optimization
- **Data Compression**: Automatic data compression
- **Lifecycle Management**: Automated data archival
- **Partitioning**: Efficient data partitioning
- **Cleanup**: Regular data cleanup procedures

### 12.2 Model Cost Management

#### 12.2.1 Training Costs
- **Spot Instances**: Use spot instances for training
- **Batch Processing**: Efficient batch training
- **Resource Monitoring**: Real-time cost monitoring
- **Budget Alerts**: Cost threshold alerts

#### 12.2.2 Inference Costs
- **Model Optimization**: Efficient model architectures
- **Batch Predictions**: Batch processing for efficiency
- **Caching**: Prediction result caching
- **Resource Scaling**: Dynamic resource scaling

## 13. Implementation Roadmap

### 13.1 Phase 1: Foundation (Weeks 1-4)
- **Data Infrastructure**: Set up data pipelines and storage
- **Feature Engineering**: Implement feature creation framework
- **Baseline Models**: Develop and validate baseline models
- **Monitoring**: Establish basic monitoring and alerting

### 13.2 Phase 2: Advanced Models (Weeks 5-8)
- **ML Models**: Implement advanced machine learning models
- **Ensemble Methods**: Develop ensemble approaches
- **Hyperparameter Tuning**: Optimize model parameters
- **Validation**: Comprehensive model validation

### 13.3 Phase 3: Production (Weeks 9-12)
- **Model Serving**: Deploy production model serving
- **API Development**: Create prediction APIs
- **User Interface**: Develop user dashboards
- **Documentation**: Complete system documentation

### 13.4 Phase 4: Optimization (Weeks 13-16)
- **Performance Tuning**: Optimize system performance
- **Cost Optimization**: Implement cost-saving measures
- **Advanced Features**: Add advanced analytics features
- **Scaling**: Scale to additional warehouses

## 14. Risk Mitigation

### 14.1 Technical Risks

#### 14.1.1 Data Quality Risks
- **Mitigation**: Robust data validation and quality checks
- **Monitoring**: Continuous data quality monitoring
- **Backup**: Alternative data sources and validation methods

#### 14.1.2 Model Performance Risks
- **Mitigation**: Multiple model approaches and ensemble methods
- **Monitoring**: Real-time model performance monitoring
- **Fallback**: Baseline model fallback mechanisms

### 14.2 Operational Risks

#### 14.2.1 System Availability Risks
- **Mitigation**: High availability architecture and redundancy
- **Monitoring**: Comprehensive system monitoring
- **Recovery**: Automated recovery procedures

#### 14.2.2 Security Risks
- **Mitigation**: Comprehensive security framework
- **Monitoring**: Security monitoring and alerting
- **Compliance**: Regular security audits and compliance checks

## 15. Success Metrics and KPIs

### 15.1 Technical Metrics
- **Model Accuracy**: MAPE < 15%, MAE < 50 credits
- **System Performance**: 99.9% uptime, < 5s response time
- **Data Quality**: 99.5% data completeness, < 1% error rate
- **Cost Efficiency**: 20% reduction in compute costs

### 15.2 Business Metrics
- **Cost Savings**: 10-20% reduction in warehouse costs
- **Planning Accuracy**: 80% improvement in budget accuracy
- **User Adoption**: 90% stakeholder satisfaction
- **ROI**: Positive ROI within 6 months

---

**Document Control**
- **Version History**: Track all changes and updates
- **Review Process**: Regular technical reviews with architecture team
- **Approval**: Required sign-offs from technical leads and stakeholders
- **Distribution**: Controlled access to development and operations teams
