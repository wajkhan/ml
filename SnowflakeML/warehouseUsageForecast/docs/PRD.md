# Product Requirements Document (PRD)
## Snowflake Warehouse Credit Usage Forecasting Model

**Version:** 1.0  
**Date:** September 9, 2025  
**Project:** Warehouse Usage Forecast  
**Author:** ML Engineering Team  

---

## 1. Executive Summary

This project aims to develop a machine learning model that predicts Snowflake warehouse credit usage for the next 12 months based on historical usage data from the past 2 years. The model will leverage comprehensive data from Snowflake's Account Usage schema to provide accurate forecasts for resource planning and cost optimization.

## 2. Business Objectives

### Primary Goals
- **Predictive Accuracy**: Forecast monthly warehouse credit usage with high accuracy for 12-month horizon
- **Cost Optimization**: Enable proactive resource planning and budget allocation
- **Resource Planning**: Support capacity planning and warehouse sizing decisions
- **Operational Efficiency**: Reduce unexpected cost spikes and optimize warehouse utilization

### Success Metrics
- **Model Accuracy**: MAPE (Mean Absolute Percentage Error) < 15%
- **Business Impact**: Enable 10-20% cost savings through better resource planning
- **Prediction Horizon**: Accurate forecasts for 12 months ahead
- **Coverage**: Support all warehouse types and sizes in the account

## 3. Data Sources and Schema Analysis

Based on the [Snowflake Account Usage documentation](https://docs.snowflake.com/en/sql-reference/account-usage), the following key data sources will be utilized:

### 3.1 Primary Data Sources

#### WAREHOUSE_METERING_HISTORY
- **Purpose**: Core credit consumption data
- **Retention**: 1 year
- **Key Columns**:
  - `WAREHOUSE_NAME`: Warehouse identifier
  - `START_TIME`: Hourly interval start
  - `END_TIME`: Hourly interval end
  - `CREDITS_USED`: Total credits consumed
  - `CREDITS_USED_COMPUTE`: Compute credits
  - `CREDITS_USED_CLOUD_SERVICES`: Cloud services credits

#### QUERY_HISTORY
- **Purpose**: Query execution patterns and performance
- **Retention**: 1 year
- **Key Columns**:
  - `QUERY_ID`: Unique query identifier
  - `WAREHOUSE_NAME`: Associated warehouse
  - `START_TIME`: Query execution start
  - `EXECUTION_TIME`: Query execution duration
  - `TOTAL_ELAPSED_TIME`: Total time including queuing
  - `ROWS_PRODUCED`: Result set size
  - `BYTES_SCANNED`: Data volume processed
  - `QUERY_TYPE`: Type of operation (SELECT, INSERT, etc.)
  - `WAREHOUSE_SIZE`: Warehouse size at execution time

#### WAREHOUSE_LOAD_HISTORY
- **Purpose**: Warehouse utilization and load patterns
- **Key Columns**:
  - `WAREHOUSE_NAME`: Warehouse identifier
  - `START_TIME`: Time interval start
  - `END_TIME`: Time interval end
  - `AVG_RUNNING`: Average running queries
  - `AVG_QUEUED_LOAD`: Average queued load
  - `AVG_QUEUED_PROVISIONING`: Average provisioning queue
  - `AVG_BLOCKED`: Average blocked queries

#### WAREHOUSE_EVENTS_HISTORY
- **Purpose**: Warehouse lifecycle events
- **Key Columns**:
  - `WAREHOUSE_NAME`: Warehouse identifier
  - `EVENT_NAME`: Event type (RESUME, SUSPEND, etc.)
  - `EVENT_TIMESTAMP`: When event occurred
  - `WAREHOUSE_SIZE`: Warehouse size during event

### 3.2 Secondary Data Sources

#### WAREHOUSE_UTILIZATION (Private Preview)
- **Purpose**: Detailed resource consumption metrics
- **Key Columns**:
  - `WAREHOUSE_ID`: Unique warehouse identifier
  - `WAREHOUSE_NAME`: Warehouse name
  - `START_TIME`: Measurement interval start
  - `END_TIME`: Measurement interval end
  - `UTILIZATION`: Resource utilization percentage
  - `NUMBER_OF_QUERIES_RUNNING`: Active query count

#### SESSIONS
- **Purpose**: User session patterns
- **Key Columns**:
  - `SESSION_ID`: Unique session identifier
  - `USER_NAME`: Session user
  - `WAREHOUSE_NAME`: Associated warehouse
  - `CREATED_ON`: Session start time
  - `CLIENT_APPLICATION_ID`: Client application type

## 4. Feature Engineering Strategy

### 4.1 Temporal Features
- **Seasonality Indicators**:
  - Day of week (1-7)
  - Month (1-12)
  - Quarter (1-4)
  - Business day vs. weekend
  - Holiday indicators
  - Fiscal period markers

- **Time-based Aggregations**:
  - Rolling averages (7-day, 30-day, 90-day)
  - Year-over-year comparisons
  - Trend indicators (slope, acceleration)

### 4.2 Warehouse Configuration Features
- **Size and Scale**:
  - Warehouse size (X-Small, Small, Medium, Large, X-Large, 2X-Large, etc.)
  - Number of clusters
  - Auto-suspend timeout
  - Auto-resume settings
  - Resource monitor configurations

- **Operational Settings**:
  - Statement timeout
  - Statement queued timeout
  - Max concurrency level
  - Scaling policy (Standard vs. Economy)

### 4.3 Usage Pattern Features
- **Daily Aggregations**:
  - Total credits consumed per day
  - Number of queries executed
  - Average query execution time
  - Total bytes scanned
  - Peak usage hours
  - Idle time percentage

- **Query Characteristics**:
  - Query type distribution (SELECT, INSERT, UPDATE, etc.)
  - Average rows produced
  - Data scanning efficiency
  - Query complexity indicators

### 4.4 Performance and Load Features
- **Utilization Metrics**:
  - Average warehouse utilization
  - Peak utilization periods
  - Queue time patterns
  - Blocking incidents
  - Provisioning delays

- **Efficiency Indicators**:
  - Credits per query ratio
  - Data scanned per credit
  - Query success rate
  - Error patterns

### 4.5 Business Context Features
- **User Activity**:
  - Number of active users per day
  - User session patterns
  - Application usage patterns
  - Client type distribution

- **Data Volume Indicators**:
  - Database size growth
  - Table access patterns
  - Data freshness requirements

## 5. Model Architecture and Selection

### 5.1 Model Candidates

#### Time Series Models
1. **Prophet**
   - Advantages: Handles seasonality, holidays, trend changes
   - Use case: Baseline forecasting with automatic seasonality detection

2. **ARIMA/SARIMA**
   - Advantages: Statistical rigor, interpretable parameters
   - Use case: Linear trend and seasonal patterns

3. **Exponential Smoothing (ETS)**
   - Advantages: Simple, handles trend and seasonality
   - Use case: Quick baseline models

#### Machine Learning Models
1. **Gradient Boosting (XGBoost/LightGBM)**
   - Advantages: Handles non-linear relationships, feature importance
   - Use case: Complex pattern recognition

2. **Random Forest**
   - Advantages: Robust to outliers, feature importance
   - Use case: Ensemble baseline

3. **Neural Networks (LSTM/GRU)**
   - Advantages: Captures complex temporal dependencies
   - Use case: Deep learning approach for complex patterns

#### Snowflake Native ML Functions
- **FORECAST()**: Built-in time series forecasting
- **ML Functions**: Native ML capabilities for feature engineering

### 5.2 Model Selection Strategy
1. **Baseline Models**: Start with simple time series models
2. **Feature Engineering**: Add complexity through feature engineering
3. **Ensemble Methods**: Combine multiple models for robustness
4. **Validation**: Use time-series cross-validation with expanding windows

## 6. Data Pipeline Architecture

### 6.1 Data Collection
- **Source**: Snowflake Account Usage schema
- **Frequency**: Daily batch processing
- **Retention**: 2 years of historical data
- **Quality Checks**: Automated data validation and anomaly detection

### 6.2 Data Processing
- **ETL Pipeline**: Snowflake stored procedures and tasks
- **Feature Engineering**: SQL-based feature creation
- **Data Validation**: Automated quality checks
- **Storage**: Snowflake tables with appropriate clustering

### 6.3 Model Training Pipeline
- **Training Schedule**: Weekly retraining with new data
- **Feature Selection**: Automated feature importance analysis
- **Hyperparameter Tuning**: Grid search and Bayesian optimization
- **Model Validation**: Time-series cross-validation

## 7. Model Evaluation and Validation

### 7.1 Evaluation Metrics
- **Primary Metrics**:
  - MAPE (Mean Absolute Percentage Error)
  - MAE (Mean Absolute Error)
  - RMSE (Root Mean Square Error)
  - SMAPE (Symmetric Mean Absolute Percentage Error)

- **Secondary Metrics**:
  - R² (Coefficient of Determination)
  - Directional Accuracy (trend prediction)
  - Peak Usage Prediction Accuracy

### 7.2 Validation Strategy
- **Time Series Cross-Validation**: Expanding window approach
- **Holdout Period**: Last 3 months for final validation
- **Backtesting**: Historical performance analysis
- **A/B Testing**: Compare with baseline methods

### 7.3 Performance Targets
- **MAPE**: < 15% for monthly predictions
- **Directional Accuracy**: > 80% for trend prediction
- **Peak Usage**: < 20% error for high-usage periods

## 8. Deployment and Monitoring

### 8.1 Deployment Strategy
- **Environment**: Snowflake Container Services or Snowpark
- **Model Registry**: Snowflake Model Registry for versioning
- **API Endpoints**: RESTful APIs for predictions
- **Integration**: Native Snowflake integration

### 8.2 Monitoring and Alerting
- **Model Performance**: Automated monitoring of prediction accuracy
- **Data Drift**: Detection of changes in input data patterns
- **Model Drift**: Detection of model performance degradation
- **Alerting**: Automated notifications for performance issues

### 8.3 Maintenance and Updates
- **Retraining Schedule**: Weekly automated retraining
- **Feature Updates**: Monthly feature engineering review
- **Model Updates**: Quarterly model architecture review
- **Performance Reviews**: Monthly business impact assessment

## 9. Risk Assessment and Mitigation

### 9.1 Technical Risks
- **Data Quality Issues**
  - Risk: Missing or corrupted data affecting model performance
  - Mitigation: Robust data validation and imputation strategies

- **Model Overfitting**
  - Risk: Model performs well on training data but poorly on new data
  - Mitigation: Cross-validation, regularization, and ensemble methods

- **Concept Drift**
  - Risk: Changing usage patterns over time
  - Mitigation: Regular retraining and adaptive model updates

### 9.2 Business Risks
- **Prediction Accuracy**
  - Risk: Inaccurate predictions leading to poor business decisions
  - Mitigation: Conservative confidence intervals and human oversight

- **Resource Constraints**
  - Risk: Insufficient compute resources for model training
  - Mitigation: Efficient model architectures and cloud scaling

### 9.3 Operational Risks
- **Data Access**
  - Risk: Loss of access to Account Usage data
  - Mitigation: Data backup and alternative data sources

- **Model Deployment**
  - Risk: Deployment failures affecting business operations
  - Mitigation: Staged deployment and rollback procedures

## 10. Implementation Timeline

### Phase 1: Data Foundation (Weeks 1-2)
- Set up data access to Account Usage schema
- Implement data collection and validation pipelines
- Create initial feature engineering framework

### Phase 2: Model Development (Weeks 3-6)
- Develop baseline time series models
- Implement feature engineering pipeline
- Train and validate initial models

### Phase 3: Advanced Modeling (Weeks 7-10)
- Implement machine learning models
- Develop ensemble methods
- Optimize hyperparameters

### Phase 4: Deployment and Monitoring (Weeks 11-12)
- Deploy models to production
- Implement monitoring and alerting
- Create user interfaces and documentation

### Phase 5: Optimization and Scaling (Weeks 13-16)
- Performance optimization
- Model refinement based on feedback
- Scale to additional warehouses

## 11. Success Criteria

### Technical Success
- Model achieves target accuracy metrics (MAPE < 15%)
- Successful deployment with 99.9% uptime
- Automated retraining pipeline operational

### Business Success
- Enables 10-20% cost savings through better planning
- Reduces unexpected cost spikes by 50%
- Improves resource utilization efficiency

### Operational Success
- Model predictions available within 24 hours of data availability
- Monitoring and alerting system operational
- Documentation and training materials complete

## 12. Appendices

### Appendix A: Data Dictionary
Detailed mapping of all features and their sources from Account Usage schema.

### Appendix B: Model Architecture Diagrams
Visual representation of the model pipeline and data flow.

### Appendix C: Evaluation Results
Detailed performance metrics and validation results.

### Appendix D: Deployment Architecture
Technical specifications for production deployment.

---

**Document Control**
- **Version History**: Track all changes and updates
- **Review Process**: Regular reviews with stakeholders
- **Approval**: Required sign-offs from technical and business teams
- **Distribution**: Controlled access to relevant team members
