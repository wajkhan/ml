# Data Foundation - Phase 1

This directory contains the data foundation components for the Snowflake Warehouse Credit Usage Forecasting Model.

## 📁 Directory Structure

```
data/
├── README.md                           # This file
├── raw/                               # Raw data extracts
├── processed/                         # Processed and cleaned data
├── features/                          # Feature engineering outputs
└── validation/                        # Data quality validation results
```

## 🗄️ Data Sources

### Primary Data Sources (Account Usage Schema)

1. **WAREHOUSE_METERING_HISTORY**
   - **Purpose**: Core credit consumption data
   - **Retention**: 1 year
   - **Key Fields**: warehouse_name, start_time, end_time, credits_used, credits_used_compute, credits_used_cloud_services

2. **QUERY_HISTORY**
   - **Purpose**: Query execution patterns and performance
   - **Retention**: 1 year
   - **Key Fields**: query_id, warehouse_name, start_time, execution_time, total_elapsed_time, rows_produced, bytes_scanned, query_type, warehouse_size

3. **WAREHOUSE_LOAD_HISTORY**
   - **Purpose**: Warehouse utilization and load patterns
   - **Key Fields**: warehouse_name, start_time, end_time, avg_running, avg_queued_load, avg_queued_provisioning, avg_blocked

4. **WAREHOUSE_EVENTS_HISTORY**
   - **Purpose**: Warehouse lifecycle events
   - **Key Fields**: warehouse_name, event_name, event_timestamp, warehouse_size

5. **SESSIONS**
   - **Purpose**: User session patterns and activity
   - **Key Fields**: session_id, user_name, warehouse_name, created_on, client_application_id

## 🔄 Data Pipeline

### 1. Data Extraction
- **Frequency**: Daily batch processing
- **Method**: SQL procedures extracting from Account Usage schema
- **Storage**: Raw data tables in `WAREHOUSE_FORECAST_DB.RAW_DATA` schema

### 2. Data Validation
- **Quality Checks**: Completeness, consistency, accuracy, timeliness
- **Anomaly Detection**: Statistical outliers, pattern anomalies, business rule violations
- **Data Drift**: Monitor distribution changes over time

### 3. Feature Engineering
- **Temporal Features**: Day of week, month, seasonality indicators, holidays
- **Warehouse Configuration**: Size, clusters, settings, age
- **Usage Patterns**: Daily aggregations, query characteristics, efficiency metrics
- **Performance Metrics**: Utilization, queue times, blocking incidents

### 4. Data Storage
- **Raw Data**: `WAREHOUSE_FORECAST_DB.RAW_DATA` schema
- **Features**: `WAREHOUSE_FORECAST_DB.FEATURES` schema
- **Models**: `WAREHOUSE_FORECAST_DB.MODELS` schema
- **Predictions**: `WAREHOUSE_FORECAST_DB.PREDICTIONS` schema

## 📊 Data Quality Framework

### Validation Rules
- **Completeness**: Check for missing values in critical fields
- **Consistency**: Validate data types and value ranges
- **Accuracy**: Cross-reference with known business rules
- **Timeliness**: Ensure data freshness within expected timeframes

### Quality Metrics
- **Data Completeness**: Target > 99.5%
- **Data Accuracy**: Target > 99%
- **Processing Time**: Target < 2 hours for daily batch
- **Data Freshness**: Target < 24 hours lag

## 🚀 Getting Started

### Prerequisites
1. Snowflake account with Account Usage schema access
2. Appropriate roles and permissions (see `sql/01_data_access_setup.sql`)
3. Project database `WAREHOUSE_FORECAST_DB` created

### Setup Steps
1. **Run Data Access Setup**:
   ```sql
   -- Execute sql/01_data_access_setup.sql
   CALL extract_initial_data();
   CALL validate_extracted_data();
   ```

2. **Run Data Exploration**:
   ```sql
   -- Execute sql/02_data_exploration.sql
   SELECT * FROM warehouse_usage_summary;
   SELECT * FROM exploration_summary;
   ```

3. **Set Up Feature Engineering**:
   ```sql
   -- Execute sql/03_feature_engineering_framework.sql
   CALL populate_daily_features(CURRENT_DATE());
   CALL validate_feature_quality();
   ```

## 📈 Data Monitoring

### Key Metrics to Monitor
- **Data Volume**: Daily record counts by source
- **Data Quality**: Completeness and accuracy scores
- **Processing Performance**: ETL execution times
- **Data Drift**: Distribution changes over time

### Alerting Thresholds
- **Data Completeness**: Alert if < 95%
- **Processing Time**: Alert if > 4 hours
- **Data Freshness**: Alert if > 48 hours lag
- **Anomaly Detection**: Alert if outlier rate > 5%

## 🔧 Maintenance

### Daily Tasks
- Execute data extraction procedures
- Run data quality validation
- Monitor processing performance
- Check for data anomalies

### Weekly Tasks
- Review data quality trends
- Update feature engineering parameters
- Analyze data drift patterns
- Optimize query performance

### Monthly Tasks
- Comprehensive data quality assessment
- Feature importance analysis
- Data retention cleanup
- Performance optimization review

## 📝 Data Dictionary

### Raw Data Tables
- `warehouse_metering_raw`: Hourly credit consumption data
- `query_history_raw`: Query execution details
- `warehouse_load_raw`: Warehouse utilization metrics
- `warehouse_events_raw`: Warehouse lifecycle events

### Feature Tables
- `warehouse_daily_features`: Daily aggregated features for ML
- `warehouse_config_features`: Warehouse configuration features

### Views
- `warehouse_usage_summary`: Overall usage statistics
- `daily_usage_patterns`: Temporal usage patterns
- `warehouse_efficiency`: Performance and efficiency metrics
- `data_quality_assessment`: Data quality metrics

## 🚨 Troubleshooting

### Common Issues
1. **Data Access Denied**: Check role permissions and Account Usage access
2. **Missing Data**: Verify data retention policies and extraction procedures
3. **Performance Issues**: Check query optimization and warehouse sizing
4. **Data Quality Issues**: Review validation rules and anomaly detection

### Support
- Check SQL logs for error details
- Review data quality validation results
- Consult Snowflake documentation for Account Usage schema
- Contact ML Engineering team for technical support

## 📚 References

- [Snowflake Account Usage Documentation](https://docs.snowflake.com/en/sql-reference/account-usage)
- [Snowflake Data Quality Best Practices](https://docs.snowflake.com/en/user-guide/data-quality)
- [Snowflake Performance Optimization](https://docs.snowflake.com/en/user-guide/performance-optimization)
- [Project PRD](../docs/PRD.md)
- [Technical Design Document](../docs/Design_Document.md)
