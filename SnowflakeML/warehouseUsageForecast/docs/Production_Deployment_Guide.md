# Production Deployment Guide
## Snowflake Warehouse Credit Usage Forecasting Model

This guide provides comprehensive instructions for deploying the ML forecasting system to production in Snowflake.

---

## 📋 Prerequisites

### **Snowflake Environment Requirements**
- ✅ Snowflake account with admin privileges
- ✅ Container Runtime enabled
- ✅ Streamlit in Snowflake enabled
- ✅ Access to create databases, schemas, and objects
- ✅ Warehouse with sufficient compute resources

### **Required Permissions**
```sql
-- Verify admin permissions
SHOW GRANTS TO ROLE <your_role>;
-- Should include: CREATE DATABASE, CREATE SCHEMA, CREATE WAREHOUSE, CREATE STREAMLIT
```

### **Infrastructure Components**
- **Database**: `WAREHOUSE_FORECAST_DB`
- **Schemas**: `RAW_DATA`, `FEATURES`, `MODELS`
- **Warehouse**: Dedicated warehouse for ML workloads
- **Compute Pool**: For Container Runtime (optional but recommended)

---

## 🚀 Step-by-Step Deployment

### **Phase 1: Infrastructure Setup**

#### **Step 1.1: Execute Data Access Setup**
```bash
# Navigate to project directory
cd SnowflakeML/warehouseUsageForecast

# Execute data access setup
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -f sql/01_data_access_setup.sql
```

**Expected Results:**
- ✅ Database `WAREHOUSE_FORECAST_DB` created
- ✅ Schemas `RAW_DATA`, `FEATURES`, `MODELS` created
- ✅ Role `ML_WAREHOUSE_FORECAST_ROLE` created
- ✅ Initial data extraction procedures created

#### **Step 1.2: Execute Data Exploration Framework**
```bash
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -f sql/02_data_exploration.sql
```

**Expected Results:**
- ✅ 10+ analysis views created
- ✅ Data quality validation procedures
- ✅ Warehouse usage summary views

#### **Step 1.3: Execute Feature Engineering Framework**
```bash
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -f sql/03_feature_engineering_framework.sql
```

**Expected Results:**
- ✅ Feature engineering procedures created
- ✅ Daily, weekly, monthly feature tables
- ✅ Automated feature generation pipeline

---

### **Phase 2: Model Infrastructure**

#### **Step 2.1: Deploy Baseline Models**
```bash
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -f sql/04_baseline_models.sql
```

**Expected Results:**
- ✅ Prophet model training procedures
- ✅ ARIMA model training procedures
- ✅ Exponential Smoothing procedures
- ✅ Model evaluation and comparison functions

#### **Step 2.2: Deploy Advanced ML Models**
```bash
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -f sql/05_advanced_ml_models.sql
```

**Expected Results:**
- ✅ XGBoost model training procedures
- ✅ Random Forest model procedures
- ✅ Neural Network model procedures
- ✅ Feature importance analysis functions

#### **Step 2.3: Deploy Ensemble Models**
```bash
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -f sql/06_ensemble_models.sql
```

**Expected Results:**
- ✅ Weighted Average ensemble procedures
- ✅ Stacking ensemble procedures
- ✅ Voting ensemble procedures
- ✅ Ensemble evaluation functions

---

### **Phase 3: Production Infrastructure**

#### **Step 3.1: Deploy Production Infrastructure**
```bash
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -f sql/07_production_infrastructure.sql
```

**Expected Results:**
- ✅ Model serving infrastructure
- ✅ Monitoring and alerting tables
- ✅ API endpoints for predictions
- ✅ Model registry and versioning

---

### **Phase 4: Application Deployment**

#### **Step 4.1: Deploy Streamlit Application**
```bash
# Make deployment script executable
chmod +x deployment/deploy.sh

# Execute deployment
./deployment/deploy.sh
```

**Alternative Manual Deployment:**
```bash
# Create Streamlit stage
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -q "CREATE STAGE IF NOT EXISTS streamlit_stage DIRECTORY = (ENABLE = TRUE);"

# Upload application files
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -q "PUT file://apps/streamlit_app.py @streamlit_stage AUTO_COMPRESS=FALSE OVERWRITE=TRUE;"
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -q "PUT file://apps/config.py @streamlit_stage AUTO_COMPRESS=FALSE OVERWRITE=TRUE;"
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -q "PUT file://apps/requirements.txt @streamlit_stage AUTO_COMPRESS=FALSE OVERWRITE=TRUE;"

# Create Streamlit application
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -q "CREATE OR REPLACE STREAMLIT warehouse_forecast_app ROOT_LOCATION = '@streamlit_stage' MAIN_FILE = '/streamlit_app.py' QUERY_WAREHOUSE = '<your_warehouse>';"
```

**Expected Results:**
- ✅ Streamlit application deployed
- ✅ Application accessible via Snowsight
- ✅ Interactive forecasting dashboard available

---

### **Phase 5: Monitoring Setup**

#### **Step 5.1: Deploy Monitoring Dashboard**
```bash
# Create monitoring stage
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -q "CREATE STAGE IF NOT EXISTS monitoring_stage DIRECTORY = (ENABLE = TRUE);"

# Upload monitoring files
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -q "PUT file://monitoring/monitoring_dashboard.py @monitoring_stage AUTO_COMPRESS=FALSE OVERWRITE=TRUE;"

# Create monitoring Streamlit app
snowsql -u <username> -p <password> -a <account> -r <role> -w <warehouse> -d <database> -s <schema> -q "CREATE OR REPLACE STREAMLIT monitoring_dashboard ROOT_LOCATION = '@monitoring_stage' MAIN_FILE = '/monitoring_dashboard.py' QUERY_WAREHOUSE = '<your_warehouse>';"
```

**Expected Results:**
- ✅ Monitoring dashboard deployed
- ✅ Real-time system health monitoring
- ✅ Model performance tracking
- ✅ Alerting system active

---

## 🔧 Configuration

### **Environment Configuration**

#### **Update Configuration Files**
```python
# apps/config.py
SNOWFLAKE_CONNECTION_PARAMS = {
    "account": "your_account_identifier",
    "user": "your_user",
    "password": "your_password",
    "role": "ML_WAREHOUSE_FORECAST_ROLE",
    "warehouse": "your_warehouse_name",
    "database": "WAREHOUSE_FORECAST_DB",
    "schema": "PUBLIC"
}

APP_TITLE = "Snowflake Warehouse Credit Usage Forecast"
FORECAST_HORIZON_MONTHS = 12
```

#### **Deployment Script Configuration**
```bash
# deployment/deploy.sh
SNOWFLAKE_USER="your_user"
SNOWFLAKE_PASSWORD="your_password"
SNOWFLAKE_ACCOUNT="your_account"
SNOWFLAKE_ROLE="ML_WAREHOUSE_FORECAST_ROLE"
SNOWFLAKE_WAREHOUSE="your_warehouse"
SNOWFLAKE_DATABASE="WAREHOUSE_FORECAST_DB"
SNOWFLAKE_SCHEMA="PUBLIC"
```

---

## ✅ Verification and Testing

### **Post-Deployment Verification**

#### **1. Database and Schema Verification**
```sql
-- Verify database exists
SHOW DATABASES LIKE 'WAREHOUSE_FORECAST_DB';

-- Verify schemas exist
SHOW SCHEMAS IN DATABASE WAREHOUSE_FORECAST_DB;

-- Verify tables exist
SHOW TABLES IN SCHEMA WAREHOUSE_FORECAST_DB.RAW_DATA;
SHOW TABLES IN SCHEMA WAREHOUSE_FORECAST_DB.FEATURES;
SHOW TABLES IN SCHEMA WAREHOUSE_FORECAST_DB.MODELS;
```

#### **2. Application Verification**
```sql
-- Verify Streamlit applications
SHOW STREAMLITS;

-- Test application access
SELECT SYSTEM$GET_STREAMLIT_URL('warehouse_forecast_app');
SELECT SYSTEM$GET_STREAMLIT_URL('monitoring_dashboard');
```

#### **3. Model Infrastructure Verification**
```sql
-- Test model training procedures
CALL WAREHOUSE_FORECAST_DB.MODELS.TRAIN_PROPHET_MODEL('COMPUTE_WH');

-- Test forecast generation
CALL WAREHOUSE_FORECAST_DB.MODELS.GENERATE_FORECAST('COMPUTE_WH', 30);
```

#### **4. Data Pipeline Verification**
```sql
-- Test data extraction
CALL WAREHOUSE_FORECAST_DB.RAW_DATA.EXTRACT_INITIAL_DATA();

-- Test feature engineering
CALL WAREHOUSE_FORECAST_DB.FEATURES.POPULATE_DAILY_FEATURES(CURRENT_DATE());
```

---

## 🔧 Troubleshooting

### **Common Deployment Issues**

#### **Issue 1: Permission Denied**
```
Error: Insufficient privileges to create database
```
**Solution:**
```sql
-- Grant required permissions
GRANT CREATE DATABASE ON ACCOUNT TO ROLE <your_role>;
GRANT CREATE SCHEMA ON DATABASE <database> TO ROLE <your_role>;
GRANT CREATE TABLE ON SCHEMA <schema> TO ROLE <your_role>;
```

#### **Issue 2: Streamlit Not Enabled**
```
Error: Streamlit in Snowflake not enabled
```
**Solution:**
- Contact Snowflake support to enable Streamlit
- Verify account has Streamlit entitlement

#### **Issue 3: Container Runtime Issues**
```
Error: Container Runtime not available
```
**Solution:**
- Verify Container Runtime is enabled in your account
- Check compute pool configuration
- Use Warehouse Runtime as fallback

#### **Issue 4: Model Training Failures**
```
Error: Model training procedure failed
```
**Solution:**
- Verify sufficient data exists
- Check warehouse size and compute resources
- Review error logs in Snowflake

---

## 📊 Performance Optimization

### **Warehouse Sizing**
```sql
-- Recommended warehouse sizes
-- Development: X-Small (1 credit/hour)
-- Testing: Small (2 credits/hour)
-- Production: Medium (4 credits/hour) or larger
```

### **Compute Pool Configuration**
```sql
-- Recommended compute pool settings
-- CPU: 2-4 nodes for model training
-- GPU: 1-2 nodes for deep learning models
-- Memory: 16GB+ per node
```

### **Data Optimization**
```sql
-- Optimize table clustering
ALTER TABLE WAREHOUSE_FORECAST_DB.RAW_DATA.WAREHOUSE_METERING_HISTORY_2Y 
CLUSTER BY (WAREHOUSE_NAME, START_TIME);

-- Create materialized views for frequently accessed data
CREATE MATERIALIZED VIEW WAREHOUSE_FORECAST_DB.FEATURES.DAILY_WAREHOUSE_SUMMARY AS
SELECT * FROM WAREHOUSE_FORECAST_DB.FEATURES.DAILY_WAREHOUSE_FEATURES;
```

---

## 🎯 Success Criteria

### **Deployment Success Indicators**
- ✅ All databases and schemas created successfully
- ✅ All SQL procedures and functions deployed
- ✅ Streamlit applications accessible and functional
- ✅ Model training procedures execute without errors
- ✅ Forecast generation working correctly
- ✅ Monitoring dashboard displaying real-time data

### **Performance Benchmarks**
- ✅ Model training completes within 10 minutes
- ✅ Forecast generation completes within 2 minutes
- ✅ Streamlit application loads within 5 seconds
- ✅ Data pipeline processes 2 years of data within 30 minutes

---

## 🚀 Next Steps After Deployment

1. **Execute Initial Model Training**: Run the complete ML pipeline
2. **Generate Initial Forecasts**: Create baseline predictions
3. **Set Up Automation**: Schedule regular model retraining
4. **Configure Alerting**: Set up cost and performance alerts
5. **User Training**: Train end users on the Streamlit application
6. **Documentation**: Create user guides and operational procedures

---

## 📞 Support and Maintenance

### **Regular Maintenance Tasks**
- **Weekly**: Review model performance and accuracy
- **Monthly**: Retrain models with new data
- **Quarterly**: Review and optimize warehouse sizing
- **Annually**: Review and update model architecture

### **Monitoring and Alerting**
- Set up alerts for model performance degradation
- Monitor forecast accuracy vs actual usage
- Track system performance and resource utilization
- Alert on data quality issues

**Total Deployment Time**: 2-4 hours depending on data volume and system resources
