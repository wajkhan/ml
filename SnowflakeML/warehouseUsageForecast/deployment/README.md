# Deployment Guide - Phase 3: Production Deployment

This directory contains deployment scripts and configuration for the Snowflake Warehouse Credit Usage Forecasting Model.

## 📁 Directory Structure

```
deployment/
├── README.md                    # This file
├── deploy.sh                    # Main deployment script
├── config/                      # Configuration files
│   ├── production.yaml         # Production configuration
│   ├── staging.yaml            # Staging configuration
│   └── development.yaml        # Development configuration
├── scripts/                     # Deployment scripts
│   ├── setup_environment.sh    # Environment setup
│   ├── backup.sh               # Backup script
│   └── health_check.sh         # Health check script
└── docker/                      # Docker configuration
    ├── Dockerfile              # Streamlit app Dockerfile
    ├── docker-compose.yml      # Docker Compose configuration
    └── nginx.conf              # Nginx configuration
```

## 🚀 Quick Start

### Prerequisites

1. **Snowflake CLI (SnowSQL)**
   ```bash
   # Install SnowSQL
   curl -O https://sfc-repo.snowflakecomputing.com/snowsql/bootstrap/1.2/linux_x86_64/snowsql-1.2.26-linux_x86_64.bash
   bash snowsql-1.2.26-linux_x86_64.bash
   ```

2. **Python 3.8+**
   ```bash
   # Install Python dependencies
   pip install -r apps/requirements.txt
   ```

3. **Environment Variables**
   ```bash
   export SNOWFLAKE_ACCOUNT="your-account"
   export SNOWFLAKE_USER="your-username"
   export SNOWFLAKE_PASSWORD="your-password"
   export SNOWFLAKE_WAREHOUSE="COMPUTE_WH"
   export SNOWFLAKE_DATABASE="WAREHOUSE_FORECAST_PROD"
   export SNOWFLAKE_SCHEMA="SERVING"
   ```

### Deployment Commands

```bash
# Full deployment
./deploy.sh deploy

# Health checks only
./deploy.sh health

# Start application
./deploy.sh start

# Stop application
./deploy.sh stop

# Create backup
./deploy.sh backup

# Show help
./deploy.sh help
```

## 📋 Deployment Steps

### 1. Environment Setup

```bash
# Set environment variables
export SNOWFLAKE_ACCOUNT="your-account"
export SNOWFLAKE_USER="your-username"
export SNOWFLAKE_PASSWORD="your-password"

# Verify prerequisites
./deploy.sh health
```

### 2. SQL Scripts Deployment

The deployment script will execute SQL scripts in the following order:

1. **01_data_access_setup.sql** - Database and schema setup
2. **02_data_exploration.sql** - Data exploration views
3. **03_feature_engineering_framework.sql** - Feature engineering
4. **04_baseline_models.sql** - Baseline time series models
5. **05_advanced_ml_models.sql** - Advanced ML models
6. **06_ensemble_models.sql** - Ensemble methods
7. **07_production_infrastructure.sql** - Production infrastructure

### 3. Streamlit Application Deployment

```bash
# Install dependencies
cd apps
pip install -r requirements.txt
cd ..

# Start application
./deploy.sh start
```

### 4. Monitoring Setup

```bash
# Set up monitoring
./deploy.sh health

# Access monitoring dashboard
# http://localhost:8502
```

## 🔧 Configuration

### Environment Configuration

Create a `.env` file in the project root:

```env
# Snowflake Configuration
SNOWFLAKE_ACCOUNT=your-account
SNOWFLAKE_USER=your-username
SNOWFLAKE_PASSWORD=your-password
SNOWFLAKE_WAREHOUSE=COMPUTE_WH
SNOWFLAKE_DATABASE=WAREHOUSE_FORECAST_PROD
SNOWFLAKE_SCHEMA=SERVING
SNOWFLAKE_ROLE=ACCOUNTADMIN

# Application Configuration
STREAMLIT_PORT=8501
STREAMLIT_HOST=0.0.0.0
STREAMLIT_HEADLESS=true

# Monitoring Configuration
MONITORING_PORT=8502
ALERT_EMAIL=admin@company.com
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/...
```

### Streamlit Configuration

The deployment script creates `streamlit_config.toml`:

```toml
[global]
developmentMode = false

[server]
port = 8501
headless = true
enableCORS = false
enableXsrfProtection = true

[browser]
gatherUsageStats = false

[theme]
primaryColor = "#1f77b4"
backgroundColor = "#ffffff"
secondaryBackgroundColor = "#f0f2f6"
textColor = "#262730"
```

### Monitoring Configuration

The deployment script creates `monitoring_config.yaml`:

```yaml
monitoring:
  refresh_interval: 300  # 5 minutes
  alert_thresholds:
    response_time_ms: 5000
    success_rate_percent: 95
    error_rate_percent: 5
  notification_channels:
    - "email"
    - "slack"

alerts:
  email:
    smtp_server: "smtp.gmail.com"
    smtp_port: 587
    username: "${EMAIL_USERNAME}"
    password: "${EMAIL_PASSWORD}"
    to_addresses:
      - "admin@company.com"
  
  slack:
    webhook_url: "${SLACK_WEBHOOK_URL}"
    channel: "#alerts"
```

## 🐳 Docker Deployment

### Docker Compose

```yaml
version: '3.8'

services:
  streamlit-app:
    build: ./docker
    ports:
      - "8501:8501"
    environment:
      - SNOWFLAKE_ACCOUNT=${SNOWFLAKE_ACCOUNT}
      - SNOWFLAKE_USER=${SNOWFLAKE_USER}
      - SNOWFLAKE_PASSWORD=${SNOWFLAKE_PASSWORD}
      - SNOWFLAKE_WAREHOUSE=${SNOWFLAKE_WAREHOUSE}
      - SNOWFLAKE_DATABASE=${SNOWFLAKE_DATABASE}
      - SNOWFLAKE_SCHEMA=${SNOWFLAKE_SCHEMA}
    volumes:
      - ./apps:/app
    restart: unless-stopped

  monitoring:
    build: ./docker
    ports:
      - "8502:8502"
    environment:
      - SNOWFLAKE_ACCOUNT=${SNOWFLAKE_ACCOUNT}
      - SNOWFLAKE_USER=${SNOWFLAKE_USER}
      - SNOWFLAKE_PASSWORD=${SNOWFLAKE_PASSWORD}
      - SNOWFLAKE_WAREHOUSE=${SNOWFLAKE_WAREHOUSE}
      - SNOWFLAKE_DATABASE=${SNOWFLAKE_DATABASE}
      - SNOWFLAKE_SCHEMA=${SNOWFLAKE_SCHEMA}
    volumes:
      - ./monitoring:/app
    restart: unless-stopped

  nginx:
    image: nginx:alpine
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./docker/nginx.conf:/etc/nginx/nginx.conf
      - ./ssl:/etc/nginx/ssl
    depends_on:
      - streamlit-app
      - monitoring
    restart: unless-stopped
```

### Docker Commands

```bash
# Build and start services
docker-compose up -d

# View logs
docker-compose logs -f

# Stop services
docker-compose down

# Rebuild services
docker-compose up -d --build
```

## 🔍 Health Checks

### Automated Health Checks

The deployment script includes automated health checks:

1. **Snowflake Connection Test**
   ```sql
   SELECT CURRENT_VERSION();
   ```

2. **Model Serving Test**
   ```sql
   CALL WAREHOUSE_FORECAST_PROD.SERVING.serve_predictions('COMPUTE_WH', 'STACKING_ENSEMBLE', 7, TRUE);
   ```

3. **Monitoring Test**
   ```sql
   CALL WAREHOUSE_FORECAST_PROD.MONITORING.collect_serving_metrics();
   ```

### Manual Health Checks

```bash
# Check application status
curl http://localhost:8501/healthz

# Check monitoring status
curl http://localhost:8502/healthz

# Check Snowflake connection
snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -q "SELECT CURRENT_VERSION();"
```

## 📊 Monitoring and Alerting

### Access Points

- **Main Application**: http://localhost:8501
- **Monitoring Dashboard**: http://localhost:8502
- **Health Check**: http://localhost:8501/healthz

### Key Metrics

1. **System Availability**: Percentage of successful requests
2. **Response Time**: Average response time in milliseconds
3. **Error Rate**: Percentage of failed requests
4. **Prediction Volume**: Number of predictions served
5. **Model Performance**: Accuracy and performance metrics

### Alert Thresholds

- **Response Time**: > 5000ms (Critical)
- **Success Rate**: < 95% (High)
- **Error Rate**: > 5% (Medium)
- **System Availability**: < 99% (Critical)

## 🔄 Backup and Recovery

### Automated Backups

```bash
# Create backup
./deploy.sh backup

# Restore from backup
./scripts/restore.sh backups/20231201_120000
```

### Backup Contents

- SQL scripts and configurations
- Application code and dependencies
- Monitoring configurations
- Deployment scripts and documentation

### Recovery Procedures

1. **Database Recovery**
   ```sql
   -- Restore from backup
   CREATE DATABASE WAREHOUSE_FORECAST_PROD_RESTORED;
   -- Restore data from backup files
   ```

2. **Application Recovery**
   ```bash
   # Restore application
   cp -r backups/20231201_120000/apps ./
   pip install -r apps/requirements.txt
   ./deploy.sh start
   ```

## 🚨 Troubleshooting

### Common Issues

1. **Connection Failures**
   - Verify Snowflake credentials
   - Check network connectivity
   - Validate account identifier

2. **Model Training Failures**
   - Check data availability
   - Verify feature engineering
   - Review model configurations

3. **Performance Issues**
   - Monitor resource usage
   - Check query performance
   - Optimize model configurations

### Log Locations

- **Application Logs**: `logs/streamlit.log`
- **Deployment Logs**: `logs/deployment.log`
- **Monitoring Logs**: `logs/monitoring.log`

### Support

For issues and support:

1. Check the troubleshooting guide
2. Review log files
3. Run health checks
4. Contact the development team

## 📚 Additional Resources

- [Project PRD](../docs/PRD.md)
- [Technical Design Document](../docs/Design_Document.md)
- [Model Documentation](../models/README.md)
- [Streamlit Documentation](https://docs.streamlit.io/)
- [Snowflake Documentation](https://docs.snowflake.com/)
