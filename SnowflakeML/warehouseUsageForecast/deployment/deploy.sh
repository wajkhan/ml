#!/bin/bash

# =====================================================
# Deployment Script for Snowflake Warehouse Credit Usage Forecasting Model
# Phase 3: Production Deployment
# =====================================================

set -e  # Exit on any error

# Configuration
PROJECT_NAME="warehouse-usage-forecast"
SNOWFLAKE_ACCOUNT="${SNOWFLAKE_ACCOUNT:-}"
SNOWFLAKE_USER="${SNOWFLAKE_USER:-}"
SNOWFLAKE_PASSWORD="${SNOWFLAKE_PASSWORD:-}"
SNOWFLAKE_WAREHOUSE="${SNOWFLAKE_WAREHOUSE:-COMPUTE_WH}"
SNOWFLAKE_DATABASE="${SNOWFLAKE_DATABASE:-WAREHOUSE_FORECAST_PROD}"
SNOWFLAKE_SCHEMA="${SNOWFLAKE_SCHEMA:-SERVING}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."
    
    # Check if Snowflake CLI is installed
    if ! command -v snowsql &> /dev/null; then
        log_error "SnowSQL CLI is not installed. Please install it first."
        exit 1
    fi
    
    # Check if Python is installed
    if ! command -v python3 &> /dev/null; then
        log_error "Python 3 is not installed. Please install it first."
        exit 1
    fi
    
    # Check if required environment variables are set
    if [ -z "$SNOWFLAKE_ACCOUNT" ] || [ -z "$SNOWFLAKE_USER" ] || [ -z "$SNOWFLAKE_PASSWORD" ]; then
        log_error "Required environment variables are not set:"
        log_error "  SNOWFLAKE_ACCOUNT: $SNOWFLAKE_ACCOUNT"
        log_error "  SNOWFLAKE_USER: $SNOWFLAKE_USER"
        log_error "  SNOWFLAKE_PASSWORD: [SET]"
        exit 1
    fi
    
    log_success "Prerequisites check passed"
}

# Create Snowflake connection string
create_connection_string() {
    echo "snowsql -a $SNOWFLAKE_ACCOUNT -u $SNOWFLAKE_USER -w $SNOWFLAKE_WAREHOUSE -d $SNOWFLAKE_DATABASE -s $SNOWFLAKE_SCHEMA"
}

# Deploy SQL scripts
deploy_sql_scripts() {
    log_info "Deploying SQL scripts..."
    
    # Create connection string
    CONNECTION_STRING=$(create_connection_string)
    
    # List of SQL scripts to deploy in order
    SQL_SCRIPTS=(
        "sql/01_data_access_setup.sql"
        "sql/02_data_exploration.sql"
        "sql/03_feature_engineering_framework.sql"
        "sql/04_baseline_models.sql"
        "sql/05_advanced_ml_models.sql"
        "sql/06_ensemble_models.sql"
        "sql/07_production_infrastructure.sql"
    )
    
    for script in "${SQL_SCRIPTS[@]}"; do
        if [ -f "$script" ]; then
            log_info "Deploying $script..."
            $CONNECTION_STRING -f "$script"
            log_success "Deployed $script"
        else
            log_warning "Script $script not found, skipping..."
        fi
    done
    
    log_success "SQL scripts deployment completed"
}

# Deploy Streamlit application
deploy_streamlit_app() {
    log_info "Deploying Streamlit application..."
    
    # Check if apps directory exists
    if [ ! -d "apps" ]; then
        log_error "Apps directory not found"
        exit 1
    fi
    
    # Install Python dependencies
    log_info "Installing Python dependencies..."
    cd apps
    pip install -r requirements.txt
    cd ..
    
    # Create Streamlit configuration
    log_info "Creating Streamlit configuration..."
    cat > streamlit_config.toml << EOF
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
EOF
    
    log_success "Streamlit application deployment completed"
}

# Set up monitoring
setup_monitoring() {
    log_info "Setting up monitoring..."
    
    # Create monitoring configuration
    cat > monitoring_config.yaml << EOF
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
    username: "\${EMAIL_USERNAME}"
    password: "\${EMAIL_PASSWORD}"
    to_addresses:
      - "admin@company.com"
  
  slack:
    webhook_url: "\${SLACK_WEBHOOK_URL}"
    channel: "#alerts"
EOF
    
    log_success "Monitoring setup completed"
}

# Create deployment configuration
create_deployment_config() {
    log_info "Creating deployment configuration..."
    
    cat > deployment_config.yaml << EOF
deployment:
  project_name: "$PROJECT_NAME"
  version: "1.0.0"
  environment: "production"
  
snowflake:
  account: "$SNOWFLAKE_ACCOUNT"
  user: "$SNOWFLAKE_USER"
  warehouse: "$SNOWFLAKE_WAREHOUSE"
  database: "$SNOWFLAKE_DATABASE"
  schema: "$SNOWFLAKE_SCHEMA"
  
streamlit:
  port: 8501
  host: "0.0.0.0"
  config_file: "streamlit_config.toml"
  
monitoring:
  config_file: "monitoring_config.yaml"
  log_level: "INFO"
  
backup:
  enabled: true
  schedule: "0 2 * * *"  # Daily at 2 AM
  retention_days: 30
EOF
    
    log_success "Deployment configuration created"
}

# Run health checks
run_health_checks() {
    log_info "Running health checks..."
    
    # Test Snowflake connection
    log_info "Testing Snowflake connection..."
    CONNECTION_STRING=$(create_connection_string)
    if $CONNECTION_STRING -q "SELECT CURRENT_VERSION();" > /dev/null 2>&1; then
        log_success "Snowflake connection test passed"
    else
        log_error "Snowflake connection test failed"
        exit 1
    fi
    
    # Test model serving
    log_info "Testing model serving..."
    if $CONNECTION_STRING -q "CALL WAREHOUSE_FORECAST_PROD.SERVING.serve_predictions('COMPUTE_WH', 'STACKING_ENSEMBLE', 7, TRUE);" > /dev/null 2>&1; then
        log_success "Model serving test passed"
    else
        log_warning "Model serving test failed (models may not be trained yet)"
    fi
    
    # Test monitoring
    log_info "Testing monitoring..."
    if $CONNECTION_STRING -q "CALL WAREHOUSE_FORECAST_PROD.MONITORING.collect_serving_metrics();" > /dev/null 2>&1; then
        log_success "Monitoring test passed"
    else
        log_warning "Monitoring test failed"
    fi
    
    log_success "Health checks completed"
}

# Create startup script
create_startup_script() {
    log_info "Creating startup script..."
    
    cat > start_app.sh << 'EOF'
#!/bin/bash

# Start Streamlit application
echo "Starting Warehouse Credit Usage Forecasting Application..."

# Set environment variables
export STREAMLIT_SERVER_PORT=8501
export STREAMLIT_SERVER_ADDRESS=0.0.0.0
export STREAMLIT_SERVER_HEADLESS=true

# Start the application
cd apps
streamlit run streamlit_app.py --server.port 8501 --server.address 0.0.0.0 --server.headless true
EOF
    
    chmod +x start_app.sh
    log_success "Startup script created"
}

# Create stop script
create_stop_script() {
    log_info "Creating stop script..."
    
    cat > stop_app.sh << 'EOF'
#!/bin/bash

# Stop Streamlit application
echo "Stopping Warehouse Credit Usage Forecasting Application..."

# Find and kill Streamlit processes
pkill -f "streamlit run streamlit_app.py" || true

echo "Application stopped"
EOF
    
    chmod +x stop_app.sh
    log_success "Stop script created"
}

# Create backup script
create_backup_script() {
    log_info "Creating backup script..."
    
    cat > backup.sh << 'EOF'
#!/bin/bash

# Backup script for Warehouse Credit Usage Forecasting Model
BACKUP_DIR="backups/$(date +%Y%m%d_%H%M%S)"
mkdir -p "$BACKUP_DIR"

echo "Creating backup in $BACKUP_DIR..."

# Backup SQL scripts
cp -r sql "$BACKUP_DIR/"

# Backup apps
cp -r apps "$BACKUP_DIR/"

# Backup configuration files
cp *.yaml "$BACKUP_DIR/" 2>/dev/null || true
cp *.toml "$BACKUP_DIR/" 2>/dev/null || true

# Backup deployment scripts
cp *.sh "$BACKUP_DIR/"

echo "Backup completed: $BACKUP_DIR"
EOF
    
    chmod +x backup.sh
    log_success "Backup script created"
}

# Main deployment function
main() {
    log_info "Starting deployment of Warehouse Credit Usage Forecasting Model..."
    
    # Check prerequisites
    check_prerequisites
    
    # Deploy SQL scripts
    deploy_sql_scripts
    
    # Deploy Streamlit application
    deploy_streamlit_app
    
    # Set up monitoring
    setup_monitoring
    
    # Create deployment configuration
    create_deployment_config
    
    # Create utility scripts
    create_startup_script
    create_stop_script
    create_backup_script
    
    # Run health checks
    run_health_checks
    
    log_success "Deployment completed successfully!"
    log_info "Next steps:"
    log_info "  1. Start the application: ./start_app.sh"
    log_info "  2. Access the dashboard: http://localhost:8501"
    log_info "  3. Monitor the system: Check monitoring_config.yaml"
    log_info "  4. Create backups: ./backup.sh"
}

# Parse command line arguments
case "${1:-deploy}" in
    "deploy")
        main
        ;;
    "health")
        run_health_checks
        ;;
    "backup")
        create_backup_script
        ./backup.sh
        ;;
    "start")
        create_startup_script
        ./start_app.sh
        ;;
    "stop")
        create_stop_script
        ./stop_app.sh
        ;;
    "help")
        echo "Usage: $0 [deploy|health|backup|start|stop|help]"
        echo ""
        echo "Commands:"
        echo "  deploy  - Full deployment (default)"
        echo "  health  - Run health checks only"
        echo "  backup  - Create backup"
        echo "  start   - Start the application"
        echo "  stop    - Stop the application"
        echo "  help    - Show this help message"
        ;;
    *)
        log_error "Unknown command: $1"
        echo "Use '$0 help' for usage information"
        exit 1
        ;;
esac
