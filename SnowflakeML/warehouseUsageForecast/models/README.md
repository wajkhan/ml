# Model Development - Phase 2

This directory contains the machine learning models for the Snowflake Warehouse Credit Usage Forecasting Model.

## 📁 Directory Structure

```
models/
├── README.md                           # This file
├── baseline/                          # Baseline time series models
├── advanced/                          # Advanced ML models
├── ensemble/                          # Ensemble methods
└── evaluation/                        # Model evaluation and validation
```

## 🤖 Model Architecture

### **Baseline Models** (`04_baseline_models.sql`)

#### **1. Prophet Model**
- **Purpose**: Facebook's Prophet for time series forecasting
- **Features**: Automatic seasonality detection, holiday effects, trend changes
- **Configuration**:
  - Yearly and weekly seasonality
  - Multiplicative seasonality mode
  - Changepoint prior scale: 0.05
  - Seasonality prior scale: 10.0

#### **2. ARIMA Model**
- **Purpose**: AutoRegressive Integrated Moving Average
- **Features**: Statistical time series modeling
- **Configuration**:
  - Auto-ARIMA with max parameters (5,2,5)
  - Seasonal ARIMA with 12-month period
  - Automatic parameter selection

#### **3. Exponential Smoothing (ETS)**
- **Purpose**: Exponential smoothing with trend and seasonality
- **Features**: Additive trend and seasonal components
- **Configuration**:
  - Additive trend and seasonal
  - 12-month seasonal period
  - Optimized smoothing parameters

### **Advanced ML Models** (`05_advanced_ml_models.sql`)

#### **1. XGBoost Model**
- **Purpose**: Gradient boosting for complex pattern recognition
- **Features**: 25+ engineered features, early stopping, validation split
- **Configuration**:
  - 1000 estimators, max depth 6
  - Learning rate 0.1, subsample 0.8
  - Early stopping with 50 rounds patience

#### **2. Random Forest Model**
- **Purpose**: Ensemble of decision trees for robust predictions
- **Features**: Out-of-bag scoring, bootstrap sampling
- **Configuration**:
  - 500 estimators, max depth 10
  - Min samples split 5, min samples leaf 2
  - Bootstrap enabled with OOB scoring

#### **3. Neural Network Model**
- **Purpose**: Deep learning for complex non-linear patterns
- **Features**: Multi-layer architecture with dropout
- **Configuration**:
  - Hidden layers: [64, 32, 16]
  - ReLU activation, Adam optimizer
  - 20% dropout rate, early stopping

### **Ensemble Models** (`06_ensemble_models.sql`)

#### **1. Weighted Average Ensemble**
- **Purpose**: Combine models with performance-based weights
- **Method**: Inverse MAPE weighting
- **Features**: Dynamic weight calculation, confidence intervals

#### **2. Stacking Ensemble**
- **Purpose**: Meta-learner to combine base model predictions
- **Method**: Linear regression meta-learner
- **Features**: 11 features including base predictions and context

#### **3. Voting Ensemble**
- **Purpose**: Simple average of all model predictions
- **Method**: Equal weight voting
- **Features**: Variance-based confidence intervals

## 📊 Feature Engineering

### **Advanced Features** (50+ features per warehouse per day)

#### **Temporal Features**
- Day of week, month, quarter, year
- Weekend/business day indicators
- Month/quarter/year start/end flags
- Week of year, day of year

#### **Lag Features**
- 1, 2, 3, 7, 14, 30-day lags
- Captures recent usage patterns

#### **Rolling Statistics**
- Moving averages: 7, 14, 30, 60, 90 days
- Standard deviations: 7, 30 days
- Min/max values: 7, 30 days
- Trend slopes: 7, 30 days

#### **Warehouse Configuration**
- Size (numeric), auto-suspend timeout
- Auto-resume, cluster counts
- Warehouse age, last resumed

#### **Performance Metrics**
- Utilization (avg, max, CV)
- Running queries (avg, max)
- Queue load (avg, max)
- Blocked queries (avg, max)

#### **Efficiency Features**
- Credits per query ratio
- Data scan efficiency
- Query success rate

#### **Statistical Features**
- Percentiles (25th, 50th, 75th)
- Interquartile range (IQR)
- Skewness and kurtosis
- Coefficient of variation

#### **Interaction Features**
- Size × utilization interaction
- Business day × day of week
- Volatility interactions

#### **Polynomial Features**
- Squared terms for key variables
- Non-linear relationship capture

## 🎯 Model Evaluation

### **Evaluation Metrics**
- **MAE**: Mean Absolute Error
- **MSE**: Mean Squared Error
- **RMSE**: Root Mean Squared Error
- **MAPE**: Mean Absolute Percentage Error
- **R²**: Coefficient of Determination
- **SMAPE**: Symmetric Mean Absolute Percentage Error
- **Directional Accuracy**: Trend prediction accuracy

### **Validation Strategy**
- **Time Series Cross-Validation**: Expanding window approach
- **Holdout Period**: Last 30 days for validation
- **Backtesting**: Historical performance analysis
- **A/B Testing**: Compare with baseline methods

### **Performance Targets**
- **MAPE**: < 15% for monthly predictions
- **Directional Accuracy**: > 80% for trend prediction
- **Peak Usage**: < 20% error for high-usage periods

## 🚀 Model Training Pipeline

### **Training Workflow**
```
Data Preparation → Feature Engineering → Model Training → Validation → Model Registry
       ↓                    ↓                ↓              ↓            ↓
   Raw Data → Advanced Features → Model Objects → Performance Metrics → Model Storage
```

### **Training Procedures**
1. **Baseline Models**: `train_prophet_models()`, `train_arima_models()`, `train_exponential_smoothing_models()`
2. **Advanced Models**: `train_xgboost_models()`, `train_random_forest_models()`, `train_neural_network_models()`
3. **Ensemble Models**: `create_weighted_average_ensemble()`, `train_meta_learner()`

### **Evaluation Procedures**
1. **Model Evaluation**: `evaluate_baseline_models()`, `evaluate_advanced_models()`
2. **Ensemble Evaluation**: `evaluate_ensemble_models()`
3. **Feature Importance**: `analyze_feature_importance()`

## 📈 Model Performance

### **Expected Performance by Model Type**

#### **Baseline Models**
- **Prophet**: Best for seasonal patterns, holidays
- **ARIMA**: Good for linear trends, statistical rigor
- **ETS**: Simple, handles trend and seasonality

#### **Advanced Models**
- **XGBoost**: Best for complex patterns, feature interactions
- **Random Forest**: Robust to outliers, feature importance
- **Neural Network**: Captures non-linear relationships

#### **Ensemble Models**
- **Weighted Average**: Combines strengths of all models
- **Stacking**: Meta-learner optimization
- **Voting**: Simple, robust averaging

### **Performance Comparison**
- **Best Overall**: Ensemble methods (expected 10-15% MAPE)
- **Best Individual**: XGBoost (expected 12-18% MAPE)
- **Most Robust**: Random Forest (expected 15-20% MAPE)
- **Fastest**: Exponential Smoothing (expected 18-25% MAPE)

## 🔧 Model Management

### **Model Storage**
- **Baseline Models**: `prophet_models`, `arima_models`, `exponential_smoothing_models`
- **Advanced Models**: `xgboost_models`, `random_forest_models`, `neural_network_models`
- **Ensemble Models**: `ensemble_predictions`, `meta_learner_model`

### **Model Versioning**
- **Training Date**: Timestamp of model training
- **Performance Metrics**: Stored with each model
- **Feature Importance**: Tracked for advanced models
- **Model Metadata**: Configuration and parameters

### **Model Monitoring**
- **Performance Tracking**: Continuous evaluation metrics
- **Data Drift**: Monitor input feature distributions
- **Model Drift**: Track prediction accuracy over time
- **Alerting**: Automated notifications for performance degradation

## 🎯 Prediction Generation

### **Prediction Functions**
- **Baseline**: `predict_prophet()`, `predict_arima()`, `predict_exponential_smoothing()`
- **Advanced**: `predict_xgboost()`, `predict_random_forest()`, `predict_neural_network()`
- **Ensemble**: `predict_stacking_ensemble()`, `predict_voting_ensemble()`

### **Prediction Output**
- **Forecast Date**: Target prediction date
- **Predicted Credits**: Main prediction value
- **Confidence Intervals**: Lower and upper bounds
- **Model Name**: Source model identifier

### **Prediction Horizon**
- **Short-term**: 1-7 days (high accuracy)
- **Medium-term**: 1-3 months (good accuracy)
- **Long-term**: 3-12 months (trend accuracy)

## 🚀 Getting Started

### **Prerequisites**
1. Data foundation phase completed
2. Feature engineering framework operational
3. Snowflake ML functions available
4. Appropriate compute resources

### **Training Steps**
1. **Prepare Training Data**:
   ```sql
   SELECT COUNT(*) FROM model_training_data;
   SELECT COUNT(*) FROM advanced_features;
   ```

2. **Train Baseline Models**:
   ```sql
   CALL train_prophet_models();
   CALL train_arima_models();
   CALL train_exponential_smoothing_models();
   ```

3. **Train Advanced Models**:
   ```sql
   CALL train_xgboost_models();
   CALL train_random_forest_models();
   CALL train_neural_network_models();
   ```

4. **Create Ensemble Models**:
   ```sql
   CALL create_weighted_average_ensemble('WAREHOUSE_NAME', 30);
   CALL train_meta_learner('WAREHOUSE_NAME');
   ```

5. **Evaluate Models**:
   ```sql
   CALL evaluate_baseline_models();
   CALL evaluate_advanced_models();
   CALL evaluate_ensemble_models();
   ```

6. **Generate Predictions**:
   ```sql
   SELECT * FROM predict_prophet('WAREHOUSE_NAME', 30);
   SELECT * FROM predict_stacking_ensemble('WAREHOUSE_NAME', 30);
   ```

## 📚 References

- [Snowflake ML Functions](https://docs.snowflake.com/en/user-guide/ml-functions)
- [Prophet Documentation](https://facebook.github.io/prophet/)
- [XGBoost Documentation](https://xgboost.readthedocs.io/)
- [Scikit-learn Ensemble Methods](https://scikit-learn.org/stable/modules/ensemble.html)
- [Project PRD](../docs/PRD.md)
- [Technical Design Document](../docs/Design_Document.md)
