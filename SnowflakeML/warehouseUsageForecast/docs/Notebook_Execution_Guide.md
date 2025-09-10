# Notebook Execution Guide
## Snowflake Warehouse Credit Usage Forecasting Model

This guide provides step-by-step instructions for executing the complete ML pipeline using Snowflake Notebooks.

---

## 📋 Prerequisites

### **Snowflake Environment Setup**
- ✅ Snowflake account with appropriate permissions
- ✅ Access to `SNOWFLAKE.ACCOUNT_USAGE` schema
- ✅ Container Runtime enabled (for ML workloads)
- ✅ Python 3.10 runtime available
- ✅ Required Python packages installed

### **Required Permissions**
```sql
-- Verify you have these permissions
SHOW GRANTS TO ROLE <your_role>;
-- Should include: USAGE on SNOWFLAKE database, IMPORTED PRIVILEGES on SNOWFLAKE
```

### **Python Packages**
The notebooks require these packages (automatically available in Container Runtime):
- `snowflake-snowpark-python`
- `pandas`
- `numpy`
- `plotly`
- `matplotlib`
- `seaborn`
- `scikit-learn`
- `xgboost`
- `joblib`

---

## 🚀 Step-by-Step Execution

### **Step 1: Data Exploration Notebook**

#### **1.1 Create and Open Notebook**
1. Navigate to **Snowsight** in your Snowflake account
2. Go to **Notebooks** section
3. Click **+ New Notebook**
4. Select **Container Runtime** (recommended for ML workloads)
5. Choose **Python 3.10** runtime
6. Name: `01_data_exploration`

#### **1.2 Configure Notebook Settings**
```python
# Set up notebook metadata
{
  "snowflake": {
    "runtime": "container",
    "compute_pool": "ML_POOL",  # or your compute pool
    "packages": [
      "snowflake-snowpark-python",
      "pandas",
      "plotly",
      "matplotlib",
      "seaborn"
    ]
  }
}
```

#### **1.3 Execute Data Exploration**
1. **Copy and paste** the content from `01_data_exploration.ipynb`
2. **Run all cells** sequentially (Ctrl+Shift+A)
3. **Verify outputs**:
   - ✅ Warehouse usage summary displayed
   - ✅ Interactive visualizations created
   - ✅ Training dataset created in `WAREHOUSE_FORECAST_DB.RAW_DATA.TRAINING_DATASET`

#### **1.4 Expected Results**
- **Data Overview**: Summary of warehouse usage patterns
- **Visualizations**: Interactive charts showing usage trends
- **Training Dataset**: Comprehensive dataset for model training
- **Execution Time**: ~2-5 minutes depending on data volume

---

### **Step 2: Model Training Notebook**

#### **2.1 Create Model Training Notebook**
1. Create new notebook: `02_model_training`
2. Use **Container Runtime** with **Python 3.10**
3. Configure packages:
```python
{
  "snowflake": {
    "runtime": "container",
    "packages": [
      "snowflake-snowpark-python",
      "pandas",
      "numpy",
      "plotly",
      "scikit-learn",
      "xgboost",
      "joblib"
    ]
  }
}
```

#### **2.2 Execute Model Training**
1. **Copy and paste** content from `02_model_training.ipynb`
2. **Run all cells** sequentially
3. **Monitor progress**:
   - Data loading and feature engineering
   - Model training (Random Forest, XGBoost, Linear Regression)
   - Model evaluation and comparison
   - Model artifacts saving

#### **2.3 Expected Results**
- **Trained Models**: 3 different ML models
- **Performance Metrics**: MAE, RMSE, R² scores
- **Best Model Selection**: Automatically selected based on R²
- **Model Artifacts**: `best_model.pkl`, `scaler.pkl`, `model_metadata.json`
- **Execution Time**: ~5-10 minutes depending on data volume

#### **2.4 Verify Model Artifacts**
```python
# Check if model files were created
import os
print("Model artifacts:")
print(f"- best_model.pkl: {os.path.exists('best_model.pkl')}")
print(f"- scaler.pkl: {os.path.exists('scaler.pkl')}")
print(f"- model_metadata.json: {os.path.exists('model_metadata.json')}")
```

---

### **Step 3: Forecasting Notebook**

#### **3.1 Create Forecasting Notebook**
1. Create new notebook: `03_forecasting`
2. Use **Container Runtime** with **Python 3.10**
3. Configure packages (same as Step 2)

#### **3.2 Execute Forecasting**
1. **Copy and paste** content from `03_forecasting.ipynb`
2. **Run all cells** sequentially
3. **Monitor progress**:
   - Model loading and validation
   - Feature engineering for forecasting
   - 30-day forecast generation
   - Visualization creation
   - Snowflake data persistence

#### **3.3 Expected Results**
- **30-Day Forecasts**: Daily credit usage predictions
- **Confidence Intervals**: Uncertainty quantification
- **Interactive Visualizations**: Historical vs forecasted data
- **Snowflake Integration**: Forecasts saved to `WAREHOUSE_FORECAST_DB.MODELS.FORECAST_RESULTS`
- **Execution Time**: ~3-5 minutes depending on data volume

#### **3.4 Verify Forecasts in Snowflake**
```sql
-- Check forecasts were saved
SELECT 
    COUNT(*) as total_forecasts,
    MIN(forecast_date) as earliest_forecast,
    MAX(forecast_date) as latest_forecast,
    AVG(predicted_credits) as avg_predicted_credits
FROM WAREHOUSE_FORECAST_DB.MODELS.FORECAST_RESULTS
WHERE warehouse_name = 'COMPUTE_WH';
```

---

## 🔧 Troubleshooting

### **Common Issues and Solutions**

#### **Issue 1: Permission Denied**
```
Error: Insufficient privileges to access SNOWFLAKE.ACCOUNT_USAGE
```
**Solution:**
```sql
-- Grant required permissions
GRANT IMPORTED PRIVILEGES ON DATABASE SNOWFLAKE TO ROLE <your_role>;
GRANT USAGE ON WAREHOUSE <your_warehouse> TO ROLE <your_role>;
```

#### **Issue 2: Container Runtime Not Available**
```
Error: Container Runtime not enabled
```
**Solution:**
- Contact your Snowflake administrator to enable Container Runtime
- Use Warehouse Runtime as fallback (may have limitations)

#### **Issue 3: Missing Training Dataset**
```
Error: No training data available
```
**Solution:**
- Ensure Step 1 (Data Exploration) completed successfully
- Check if `WAREHOUSE_FORECAST_DB.RAW_DATA.TRAINING_DATASET` exists
- Verify data access setup scripts were executed

#### **Issue 4: Model Loading Failed**
```
Error: No trained models available
```
**Solution:**
- Ensure Step 2 (Model Training) completed successfully
- Check if model artifacts exist in notebook directory
- Verify model files were saved correctly

#### **Issue 5: Forecast Generation Failed**
```
Error: No historical data available for forecasting
```
**Solution:**
- Ensure sufficient historical data (at least 30 days)
- Check data quality and completeness
- Verify feature engineering pipeline

---

## 📊 Success Criteria

### **Step 1 Success Indicators**
- ✅ Training dataset created with 500+ records
- ✅ Data quality metrics show >95% completeness
- ✅ Interactive visualizations display correctly
- ✅ No critical errors in execution

### **Step 2 Success Indicators**
- ✅ All 3 models trained successfully
- ✅ Best model R² score > 0.7
- ✅ Model artifacts saved correctly
- ✅ Feature importance analysis completed

### **Step 3 Success Indicators**
- ✅ 30-day forecasts generated
- ✅ Confidence intervals calculated
- ✅ Forecasts saved to Snowflake
- ✅ Visualizations created successfully

---

## 🎯 Next Steps After Execution

1. **Validate Results**: Review forecast accuracy and model performance
2. **Deploy to Production**: Use the Production Deployment Guide
3. **Set Up Monitoring**: Implement model monitoring and retraining
4. **Create Automation**: Schedule regular forecast generation

---

## 📞 Support

If you encounter issues not covered in this guide:
1. Check the troubleshooting section above
2. Review Snowflake documentation for Container Runtime
3. Verify your account permissions and setup
4. Contact your Snowflake administrator for infrastructure issues

**Execution Time Estimate**: 15-25 minutes total for all three notebooks
**Data Requirements**: Minimum 30 days of historical warehouse usage data
