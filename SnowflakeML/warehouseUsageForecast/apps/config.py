"""
Configuration management for Streamlit application
Snowflake Warehouse Credit Usage Forecasting Model
"""

import os
from typing import Dict, List, Optional
import yaml
from dataclasses import dataclass
from pathlib import Path

@dataclass
class SnowflakeConfig:
    """Snowflake connection configuration"""
    user: str
    password: str
    account: str
    warehouse: str
    database: str
    schema: str
    role: Optional[str] = None

@dataclass
class AppConfig:
    """Application configuration"""
    title: str
    page_icon: str
    layout: str
    initial_sidebar_state: str
    theme: Dict[str, str]

@dataclass
class ModelConfig:
    """Model configuration"""
    default_warehouse: str
    default_model: str
    default_horizon: int
    default_confidence: float
    max_horizon: int
    min_horizon: int

@dataclass
class MonitoringConfig:
    """Monitoring configuration"""
    refresh_interval: int
    alert_thresholds: Dict[str, float]
    notification_channels: List[str]

class ConfigManager:
    """Configuration manager for the application"""
    
    def __init__(self, config_path: Optional[str] = None):
        self.config_path = config_path or "config.yaml"
        self.config = self.load_config()
    
    def load_config(self) -> Dict:
        """Load configuration from file or environment variables"""
        config = {
            "app": {
                "title": "Warehouse Credit Usage Forecasting",
                "page_icon": "📊",
                "layout": "wide",
                "initial_sidebar_state": "expanded",
                "theme": {
                    "primary_color": "#1f77b4",
                    "background_color": "#ffffff",
                    "secondary_background_color": "#f0f2f6",
                    "text_color": "#262730"
                }
            },
            "snowflake": {
                "user": os.getenv("SNOWFLAKE_USER", ""),
                "password": os.getenv("SNOWFLAKE_PASSWORD", ""),
                "account": os.getenv("SNOWFLAKE_ACCOUNT", ""),
                "warehouse": os.getenv("SNOWFLAKE_WAREHOUSE", "COMPUTE_WH"),
                "database": os.getenv("SNOWFLAKE_DATABASE", "WAREHOUSE_FORECAST_PROD"),
                "schema": os.getenv("SNOWFLAKE_SCHEMA", "SERVING"),
                "role": os.getenv("SNOWFLAKE_ROLE", None)
            },
            "model": {
                "default_warehouse": "COMPUTE_WH",
                "default_model": "STACKING_ENSEMBLE",
                "default_horizon": 30,
                "default_confidence": 0.95,
                "max_horizon": 365,
                "min_horizon": 1
            },
            "monitoring": {
                "refresh_interval": 300,  # 5 minutes
                "alert_thresholds": {
                    "response_time_ms": 5000,
                    "success_rate_percent": 95,
                    "error_rate_percent": 5
                },
                "notification_channels": ["email", "slack"]
            }
        }
        
        # Try to load from YAML file if it exists
        if os.path.exists(self.config_path):
            try:
                with open(self.config_path, 'r') as file:
                    yaml_config = yaml.safe_load(file)
                    config.update(yaml_config)
            except Exception as e:
                print(f"Warning: Could not load config file {self.config_path}: {e}")
        
        return config
    
    def get_snowflake_config(self) -> SnowflakeConfig:
        """Get Snowflake configuration"""
        sf_config = self.config.get("snowflake", {})
        return SnowflakeConfig(
            user=sf_config.get("user", ""),
            password=sf_config.get("password", ""),
            account=sf_config.get("account", ""),
            warehouse=sf_config.get("warehouse", "COMPUTE_WH"),
            database=sf_config.get("database", "WAREHOUSE_FORECAST_PROD"),
            schema=sf_config.get("schema", "SERVING"),
            role=sf_config.get("role")
        )
    
    def get_app_config(self) -> AppConfig:
        """Get application configuration"""
        app_config = self.config.get("app", {})
        return AppConfig(
            title=app_config.get("title", "Warehouse Credit Usage Forecasting"),
            page_icon=app_config.get("page_icon", "📊"),
            layout=app_config.get("layout", "wide"),
            initial_sidebar_state=app_config.get("initial_sidebar_state", "expanded"),
            theme=app_config.get("theme", {})
        )
    
    def get_model_config(self) -> ModelConfig:
        """Get model configuration"""
        model_config = self.config.get("model", {})
        return ModelConfig(
            default_warehouse=model_config.get("default_warehouse", "COMPUTE_WH"),
            default_model=model_config.get("default_model", "STACKING_ENSEMBLE"),
            default_horizon=model_config.get("default_horizon", 30),
            default_confidence=model_config.get("default_confidence", 0.95),
            max_horizon=model_config.get("max_horizon", 365),
            min_horizon=model_config.get("min_horizon", 1)
        )
    
    def get_monitoring_config(self) -> MonitoringConfig:
        """Get monitoring configuration"""
        monitoring_config = self.config.get("monitoring", {})
        return MonitoringConfig(
            refresh_interval=monitoring_config.get("refresh_interval", 300),
            alert_thresholds=monitoring_config.get("alert_thresholds", {}),
            notification_channels=monitoring_config.get("notification_channels", [])
        )
    
    def save_config(self, config_path: Optional[str] = None):
        """Save configuration to file"""
        save_path = config_path or self.config_path
        try:
            with open(save_path, 'w') as file:
                yaml.dump(self.config, file, default_flow_style=False, indent=2)
        except Exception as e:
            print(f"Error saving config to {save_path}: {e}")

# Default configuration file content
DEFAULT_CONFIG_YAML = """
# Snowflake Warehouse Credit Usage Forecasting - Configuration

app:
  title: "Warehouse Credit Usage Forecasting"
  page_icon: "📊"
  layout: "wide"
  initial_sidebar_state: "expanded"
  theme:
    primary_color: "#1f77b4"
    background_color: "#ffffff"
    secondary_background_color: "#f0f2f6"
    text_color: "#262730"

snowflake:
  user: ""  # Set via environment variable SNOWFLAKE_USER
  password: ""  # Set via environment variable SNOWFLAKE_PASSWORD
  account: ""  # Set via environment variable SNOWFLAKE_ACCOUNT
  warehouse: "COMPUTE_WH"
  database: "WAREHOUSE_FORECAST_PROD"
  schema: "SERVING"
  role: null

model:
  default_warehouse: "COMPUTE_WH"
  default_model: "STACKING_ENSEMBLE"
  default_horizon: 30
  default_confidence: 0.95
  max_horizon: 365
  min_horizon: 1

monitoring:
  refresh_interval: 300  # 5 minutes
  alert_thresholds:
    response_time_ms: 5000
    success_rate_percent: 95
    error_rate_percent: 5
  notification_channels:
    - "email"
    - "slack"
"""

def create_default_config(config_path: str = "config.yaml"):
    """Create default configuration file"""
    try:
        with open(config_path, 'w') as file:
            file.write(DEFAULT_CONFIG_YAML)
        print(f"Default configuration created at {config_path}")
    except Exception as e:
        print(f"Error creating default config: {e}")

# Environment variable names
ENV_VARS = {
    "SNOWFLAKE_USER": "Snowflake username",
    "SNOWFLAKE_PASSWORD": "Snowflake password",
    "SNOWFLAKE_ACCOUNT": "Snowflake account identifier",
    "SNOWFLAKE_WAREHOUSE": "Snowflake warehouse name",
    "SNOWFLAKE_DATABASE": "Snowflake database name",
    "SNOWFLAKE_SCHEMA": "Snowflake schema name",
    "SNOWFLAKE_ROLE": "Snowflake role name (optional)"
}

def validate_environment():
    """Validate required environment variables"""
    missing_vars = []
    for var, description in ENV_VARS.items():
        if not os.getenv(var):
            missing_vars.append(f"{var}: {description}")
    
    if missing_vars:
        print("Warning: The following environment variables are not set:")
        for var in missing_vars:
            print(f"  - {var}")
        print("\nYou can set these in your environment or use the Streamlit UI to connect.")
        return False
    
    return True

# Global configuration instance
config_manager = ConfigManager()
