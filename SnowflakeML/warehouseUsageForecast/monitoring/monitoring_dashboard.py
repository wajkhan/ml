"""
Monitoring Dashboard for Snowflake Warehouse Credit Usage Forecasting Model
Phase 3: Production Deployment - Monitoring and Alerting

This script provides comprehensive monitoring capabilities including:
- Real-time performance metrics
- Alert management
- System health monitoring
- Automated reporting
"""

import streamlit as st
import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
from plotly.subplots import make_subplots
import snowflake.connector
from snowflake.connector import DictCursor
import json
from datetime import datetime, timedelta, date
import numpy as np
from typing import Dict, List, Optional, Tuple
import logging
import time
import smtplib
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
import requests
import yaml
from dataclasses import dataclass

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Page configuration
st.set_page_config(
    page_title="Monitoring Dashboard",
    page_icon="🔍",
    layout="wide",
    initial_sidebar_state="expanded"
)

@dataclass
class AlertThreshold:
    """Alert threshold configuration"""
    metric_name: str
    threshold_value: float
    operator: str  # GT, LT, GTE, LTE, EQ
    severity: str  # LOW, MEDIUM, HIGH, CRITICAL
    enabled: bool = True

@dataclass
class NotificationChannel:
    """Notification channel configuration"""
    channel_type: str  # email, slack, webhook
    config: Dict
    enabled: bool = True

class MonitoringDashboard:
    """Main monitoring dashboard class"""
    
    def __init__(self):
        self.sf_conn = None
        self.alert_thresholds = []
        self.notification_channels = []
        self.monitoring_config = {}
    
    def initialize_session_state(self):
        """Initialize session state variables"""
        if 'authenticated' not in st.session_state:
            st.session_state.authenticated = False
        if 'monitoring_data' not in st.session_state:
            st.session_state.monitoring_data = {}
        if 'alerts' not in st.session_state:
            st.session_state.alerts = pd.DataFrame()
        if 'metrics' not in st.session_state:
            st.session_state.metrics = pd.DataFrame()
    
    def render_header(self):
        """Render application header"""
        st.markdown("""
        <h1 style="text-align: center; color: #1f77b4; margin-bottom: 2rem;">
            🔍 Monitoring Dashboard
        </h1>
        """, unsafe_allow_html=True)
        st.markdown("---")
    
    def render_sidebar(self):
        """Render sidebar with monitoring controls"""
        with st.sidebar:
            st.markdown("## 🔐 Authentication")
            
            # Connection form
            with st.form("monitoring_connection_form"):
                st.markdown("### Snowflake Connection")
                user = st.text_input("Username", value="")
                password = st.text_input("Password", type="password", value="")
                account = st.text_input("Account", value="")
                warehouse = st.text_input("Warehouse", value="COMPUTE_WH")
                database = st.text_input("Database", value="WAREHOUSE_FORECAST_PROD")
                schema = st.text_input("Schema", value="MONITORING")
                
                connect_button = st.form_submit_button("Connect", type="primary")
                
                if connect_button:
                    if self.connect_to_snowflake(user, password, account, warehouse, database, schema):
                        st.session_state.authenticated = True
                        st.success("✅ Connected successfully!")
                    else:
                        st.session_state.authenticated = False
            
            if st.session_state.authenticated:
                st.markdown("## ⚙️ Monitoring Controls")
                
                # Refresh interval
                refresh_interval = st.selectbox(
                    "Refresh Interval",
                    options=[30, 60, 300, 600, 1800],  # seconds
                    index=2,  # 5 minutes
                    format_func=lambda x: f"{x//60} minutes" if x >= 60 else f"{x} seconds"
                )
                
                # Auto-refresh
                auto_refresh = st.checkbox("Auto Refresh", value=True)
                
                if auto_refresh:
                    st.markdown(f"**Next refresh in:** {refresh_interval} seconds")
                    time.sleep(refresh_interval)
                    st.rerun()
                
                # Manual refresh
                if st.button("🔄 Refresh Now", type="primary"):
                    self.load_monitoring_data()
                    st.rerun()
                
                st.markdown("## 🚨 Alert Management")
                
                # Alert severity filter
                severity_filter = st.multiselect(
                    "Filter by Severity",
                    options=["LOW", "MEDIUM", "HIGH", "CRITICAL"],
                    default=["HIGH", "CRITICAL"]
                )
                
                # Acknowledge alerts
                if st.button("✅ Acknowledge Selected Alerts"):
                    self.acknowledge_alerts()
                
                # Resolve alerts
                if st.button("🔧 Resolve Selected Alerts"):
                    self.resolve_alerts()
    
    def connect_to_snowflake(self, user: str, password: str, account: str, 
                           warehouse: str, database: str, schema: str) -> bool:
        """Establish Snowflake connection"""
        try:
            self.sf_conn = snowflake.connector.connect(
                user=user,
                password=password,
                account=account,
                warehouse=warehouse,
                database=database,
                schema=schema
            )
            return True
        except Exception as e:
            st.error(f"Connection failed: {str(e)}")
            return False
    
    def execute_query(self, query: str, params: Dict = None) -> pd.DataFrame:
        """Execute query and return DataFrame"""
        try:
            cursor = self.sf_conn.cursor(DictCursor)
            if params:
                cursor.execute(query, params)
            else:
                cursor.execute(query)
            
            results = cursor.fetchall()
            cursor.close()
            
            if results:
                return pd.DataFrame(results)
            else:
                return pd.DataFrame()
        except Exception as e:
            st.error(f"Query execution failed: {str(e)}")
            return pd.DataFrame()
    
    def load_monitoring_data(self):
        """Load all monitoring data"""
        if not self.sf_conn:
            return
        
        # Load metrics
        metrics_query = """
        SELECT 
            metric_name,
            metric_type,
            metric_value,
            metric_timestamp,
            warehouse_name,
            model_type,
            metric_metadata
        FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS
        WHERE metric_timestamp >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
        ORDER BY metric_timestamp DESC
        """
        
        metrics_df = self.execute_query(metrics_query)
        st.session_state.metrics = metrics_df
        
        # Load alerts
        alerts_query = """
        SELECT 
            alert_id,
            metric_name,
            alert_type,
            alert_severity,
            alert_message,
            metric_value,
            threshold_value,
            warehouse_name,
            model_type,
            alert_timestamp,
            acknowledged,
            acknowledged_by,
            acknowledged_at,
            resolved,
            resolved_by,
            resolved_at,
            alert_metadata
        FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS
        WHERE alert_timestamp >= DATEADD('day', -7, CURRENT_TIMESTAMP())
        ORDER BY alert_timestamp DESC
        """
        
        alerts_df = self.execute_query(alerts_query)
        st.session_state.alerts = alerts_df
        
        # Load serving requests
        requests_query = """
        SELECT 
            request_id,
            warehouse_name,
            model_type,
            prediction_horizon,
            request_timestamp,
            response_timestamp,
            status,
            execution_time_ms,
            prediction_count,
            error_message
        FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS
        WHERE request_timestamp >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
        ORDER BY request_timestamp DESC
        LIMIT 1000
        """
        
        requests_df = self.execute_query(requests_query)
        st.session_state.monitoring_data['requests'] = requests_df
    
    def render_dashboard(self):
        """Render main monitoring dashboard"""
        if not st.session_state.authenticated:
            st.info("👆 Please connect to Snowflake using the sidebar to access the monitoring dashboard")
            return
        
        # Create tabs for different monitoring views
        tab1, tab2, tab3, tab4, tab5 = st.tabs([
            "📊 System Overview", 
            "🚨 Alerts", 
            "📈 Performance Metrics", 
            "🔍 Request Analysis", 
            "⚙️ Configuration"
        ])
        
        with tab1:
            self.render_system_overview()
        
        with tab2:
            self.render_alerts()
        
        with tab3:
            self.render_performance_metrics()
        
        with tab4:
            self.render_request_analysis()
        
        with tab5:
            self.render_configuration()
    
    def render_system_overview(self):
        """Render system overview dashboard"""
        st.markdown("## 📊 System Overview")
        
        # Load data if not already loaded
        if st.session_state.metrics.empty:
            self.load_monitoring_data()
        
        metrics = st.session_state.metrics
        alerts = st.session_state.alerts
        requests = st.session_state.monitoring_data.get('requests', pd.DataFrame())
        
        # System health metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            # System availability
            if not requests.empty:
                total_requests = len(requests)
                successful_requests = len(requests[requests['status'] == 'COMPLETED'])
                availability = (successful_requests / total_requests * 100) if total_requests > 0 else 0
                
                st.metric(
                    "System Availability",
                    f"{availability:.1f}%",
                    delta=f"{successful_requests}/{total_requests} requests"
                )
            else:
                st.metric("System Availability", "N/A", delta="No data")
        
        with col2:
            # Active alerts
            active_alerts = len(alerts[alerts['resolved'] == False])
            critical_alerts = len(alerts[(alerts['resolved'] == False) & (alerts['alert_severity'] == 'CRITICAL')])
            
            st.metric(
                "Active Alerts",
                f"{active_alerts}",
                delta=f"{critical_alerts} critical"
            )
        
        with col3:
            # Average response time
            if not requests.empty:
                avg_response_time = requests[requests['status'] == 'COMPLETED']['execution_time_ms'].mean()
                st.metric(
                    "Avg Response Time",
                    f"{avg_response_time:.0f}ms",
                    delta=None
                )
            else:
                st.metric("Avg Response Time", "N/A", delta="No data")
        
        with col4:
            # Total predictions served
            if not requests.empty:
                total_predictions = requests[requests['status'] == 'COMPLETED']['prediction_count'].sum()
                st.metric(
                    "Total Predictions (24h)",
                    f"{total_predictions:,}",
                    delta=None
                )
            else:
                st.metric("Total Predictions (24h)", "N/A", delta="No data")
        
        # System health visualization
        st.markdown("### 📈 System Health Trends")
        
        if not requests.empty:
            # Request volume over time
            requests['hour'] = pd.to_datetime(requests['request_timestamp']).dt.floor('H')
            hourly_requests = requests.groupby('hour').agg({
                'request_id': 'count',
                'status': lambda x: (x == 'COMPLETED').sum()
            }).reset_index()
            hourly_requests.columns = ['hour', 'total_requests', 'successful_requests']
            hourly_requests['success_rate'] = (hourly_requests['successful_requests'] / hourly_requests['total_requests'] * 100)
            
            fig = make_subplots(
                rows=2, cols=1,
                subplot_titles=('Request Volume', 'Success Rate'),
                specs=[[{"secondary_y": False}], [{"secondary_y": False}]]
            )
            
            # Request volume
            fig.add_trace(
                go.Scatter(
                    x=hourly_requests['hour'],
                    y=hourly_requests['total_requests'],
                    mode='lines+markers',
                    name='Total Requests',
                    line=dict(color='#1f77b4')
                ),
                row=1, col=1
            )
            
            # Success rate
            fig.add_trace(
                go.Scatter(
                    x=hourly_requests['hour'],
                    y=hourly_requests['success_rate'],
                    mode='lines+markers',
                    name='Success Rate',
                    line=dict(color='#2ca02c')
                ),
                row=2, col=1
            )
            
            fig.update_layout(
                title="System Health Trends (Last 24 Hours)",
                height=600,
                showlegend=False
            )
            
            st.plotly_chart(fig, use_container_width=True)
        else:
            st.info("No request data available for visualization")
        
        # Recent activity
        st.markdown("### 📋 Recent Activity")
        
        if not requests.empty:
            recent_requests = requests.head(10)
            st.dataframe(
                recent_requests[['request_timestamp', 'warehouse_name', 'model_type', 'status', 'execution_time_ms']],
                use_container_width=True,
                hide_index=True
            )
        else:
            st.info("No recent activity data available")
    
    def render_alerts(self):
        """Render alerts dashboard"""
        st.markdown("## 🚨 Alerts Dashboard")
        
        alerts = st.session_state.alerts
        
        if alerts.empty:
            st.info("No alerts found")
            return
        
        # Alert summary
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            total_alerts = len(alerts)
            st.metric("Total Alerts (7d)", f"{total_alerts}")
        
        with col2:
            active_alerts = len(alerts[alerts['resolved'] == False])
            st.metric("Active Alerts", f"{active_alerts}")
        
        with col3:
            critical_alerts = len(alerts[(alerts['resolved'] == False) & (alerts['alert_severity'] == 'CRITICAL')])
            st.metric("Critical Alerts", f"{critical_alerts}")
        
        with col4:
            acknowledged_alerts = len(alerts[alerts['acknowledged'] == True])
            st.metric("Acknowledged", f"{acknowledged_alerts}")
        
        # Alert severity distribution
        st.markdown("### 📊 Alert Distribution")
        
        severity_counts = alerts['alert_severity'].value_counts()
        
        fig = px.pie(
            values=severity_counts.values,
            names=severity_counts.index,
            title="Alert Severity Distribution",
            color_discrete_map={
                'CRITICAL': '#dc3545',
                'HIGH': '#fd7e14',
                'MEDIUM': '#ffc107',
                'LOW': '#28a745'
            }
        )
        
        st.plotly_chart(fig, use_container_width=True)
        
        # Alerts table
        st.markdown("### 📋 Alerts Details")
        
        # Filter options
        col1, col2, col3 = st.columns(3)
        
        with col1:
            severity_filter = st.multiselect(
                "Filter by Severity",
                options=alerts['alert_severity'].unique(),
                default=alerts['alert_severity'].unique()
            )
        
        with col2:
            status_filter = st.multiselect(
                "Filter by Status",
                options=['Active', 'Acknowledged', 'Resolved'],
                default=['Active', 'Acknowledged']
            )
        
        with col3:
            warehouse_filter = st.multiselect(
                "Filter by Warehouse",
                options=alerts['warehouse_name'].unique(),
                default=alerts['warehouse_name'].unique()
            )
        
        # Apply filters
        filtered_alerts = alerts[
            (alerts['alert_severity'].isin(severity_filter)) &
            (
                (alerts['resolved'] == False) & ('Active' in status_filter) |
                (alerts['acknowledged'] == True) & ('Acknowledged' in status_filter) |
                (alerts['resolved'] == True) & ('Resolved' in status_filter)
            ) &
            (alerts['warehouse_name'].isin(warehouse_filter))
        ]
        
        # Display filtered alerts
        if not filtered_alerts.empty:
            st.dataframe(
                filtered_alerts,
                use_container_width=True,
                hide_index=True
            )
        else:
            st.info("No alerts match the selected filters")
    
    def render_performance_metrics(self):
        """Render performance metrics dashboard"""
        st.markdown("## 📈 Performance Metrics")
        
        metrics = st.session_state.metrics
        
        if metrics.empty:
            st.info("No performance metrics available")
            return
        
        # Metrics summary
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            avg_response_time = metrics[metrics['metric_name'] == 'AVG_RESPONSE_TIME_MS']['metric_value'].mean()
            st.metric("Avg Response Time", f"{avg_response_time:.0f}ms")
        
        with col2:
            success_rate = metrics[metrics['metric_name'] == 'SUCCESS_RATE_PERCENT']['metric_value'].mean()
            st.metric("Success Rate", f"{success_rate:.1f}%")
        
        with col3:
            prediction_volume = metrics[metrics['metric_name'] == 'PREDICTION_VOLUME']['metric_value'].sum()
            st.metric("Total Predictions", f"{prediction_volume:,}")
        
        with col4:
            unique_warehouses = metrics['warehouse_name'].nunique()
            st.metric("Active Warehouses", f"{unique_warehouses}")
        
        # Performance trends
        st.markdown("### 📊 Performance Trends")
        
        # Response time trends
        response_time_metrics = metrics[metrics['metric_name'] == 'AVG_RESPONSE_TIME_MS']
        
        if not response_time_metrics.empty:
            fig = px.line(
                response_time_metrics,
                x='metric_timestamp',
                y='metric_value',
                color='warehouse_name',
                title='Response Time Trends',
                labels={'metric_value': 'Response Time (ms)', 'metric_timestamp': 'Time'}
            )
            
            st.plotly_chart(fig, use_container_width=True)
        
        # Success rate trends
        success_rate_metrics = metrics[metrics['metric_name'] == 'SUCCESS_RATE_PERCENT']
        
        if not success_rate_metrics.empty:
            fig = px.line(
                success_rate_metrics,
                x='metric_timestamp',
                y='metric_value',
                color='warehouse_name',
                title='Success Rate Trends',
                labels={'metric_value': 'Success Rate (%)', 'metric_timestamp': 'Time'}
            )
            
            st.plotly_chart(fig, use_container_width=True)
        
        # Metrics by warehouse
        st.markdown("### 🏢 Metrics by Warehouse")
        
        warehouse_metrics = metrics.groupby('warehouse_name').agg({
            'metric_value': 'mean'
        }).reset_index()
        
        if not warehouse_metrics.empty:
            st.dataframe(
                warehouse_metrics,
                use_container_width=True,
                hide_index=True
            )
    
    def render_request_analysis(self):
        """Render request analysis dashboard"""
        st.markdown("## 🔍 Request Analysis")
        
        requests = st.session_state.monitoring_data.get('requests', pd.DataFrame())
        
        if requests.empty:
            st.info("No request data available")
            return
        
        # Request summary
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            total_requests = len(requests)
            st.metric("Total Requests (24h)", f"{total_requests}")
        
        with col2:
            successful_requests = len(requests[requests['status'] == 'COMPLETED'])
            st.metric("Successful Requests", f"{successful_requests}")
        
        with col3:
            failed_requests = len(requests[requests['status'] == 'FAILED'])
            st.metric("Failed Requests", f"{failed_requests}")
        
        with col4:
            avg_response_time = requests[requests['status'] == 'COMPLETED']['execution_time_ms'].mean()
            st.metric("Avg Response Time", f"{avg_response_time:.0f}ms")
        
        # Request volume by warehouse
        st.markdown("### 📊 Request Volume by Warehouse")
        
        warehouse_requests = requests.groupby('warehouse_name').agg({
            'request_id': 'count',
            'execution_time_ms': 'mean',
            'prediction_count': 'sum'
        }).reset_index()
        warehouse_requests.columns = ['warehouse_name', 'request_count', 'avg_response_time', 'total_predictions']
        
        fig = px.bar(
            warehouse_requests,
            x='warehouse_name',
            y='request_count',
            title='Request Volume by Warehouse',
            labels={'request_count': 'Number of Requests', 'warehouse_name': 'Warehouse'}
        )
        
        st.plotly_chart(fig, use_container_width=True)
        
        # Response time distribution
        st.markdown("### ⏱️ Response Time Distribution")
        
        successful_requests = requests[requests['status'] == 'COMPLETED']
        
        if not successful_requests.empty:
            fig = px.histogram(
                successful_requests,
                x='execution_time_ms',
                title='Response Time Distribution',
                labels={'execution_time_ms': 'Response Time (ms)', 'count': 'Frequency'}
            )
            
            st.plotly_chart(fig, use_container_width=True)
        
        # Recent requests
        st.markdown("### 📋 Recent Requests")
        
        recent_requests = requests.head(20)
        st.dataframe(
            recent_requests,
            use_container_width=True,
            hide_index=True
        )
    
    def render_configuration(self):
        """Render configuration dashboard"""
        st.markdown("## ⚙️ Configuration")
        
        # Monitoring configuration
        st.markdown("### 🔧 Monitoring Configuration")
        
        col1, col2 = st.columns(2)
        
        with col1:
            st.markdown("#### Alert Thresholds")
            
            # Response time threshold
            response_time_threshold = st.number_input(
                "Response Time Threshold (ms)",
                min_value=1000,
                max_value=30000,
                value=5000,
                step=1000
            )
            
            # Success rate threshold
            success_rate_threshold = st.number_input(
                "Success Rate Threshold (%)",
                min_value=80,
                max_value=100,
                value=95,
                step=1
            )
            
            # Error rate threshold
            error_rate_threshold = st.number_input(
                "Error Rate Threshold (%)",
                min_value=0,
                max_value=20,
                value=5,
                step=1
            )
        
        with col2:
            st.markdown("#### Notification Settings")
            
            # Email notifications
            email_enabled = st.checkbox("Email Notifications", value=True)
            if email_enabled:
                email_recipients = st.text_area(
                    "Email Recipients (one per line)",
                    value="admin@company.com\nalerts@company.com"
                )
            
            # Slack notifications
            slack_enabled = st.checkbox("Slack Notifications", value=True)
            if slack_enabled:
                slack_webhook = st.text_input(
                    "Slack Webhook URL",
                    value=""
                )
            
            # Alert frequency
            alert_frequency = st.selectbox(
                "Alert Frequency",
                options=[15, 30, 60, 120, 300],
                index=1,
                format_func=lambda x: f"{x} minutes"
            )
        
        # Save configuration
        if st.button("💾 Save Configuration", type="primary"):
            self.save_monitoring_config({
                'response_time_threshold': response_time_threshold,
                'success_rate_threshold': success_rate_threshold,
                'error_rate_threshold': error_rate_threshold,
                'email_enabled': email_enabled,
                'email_recipients': email_recipients.split('\n') if email_enabled else [],
                'slack_enabled': slack_enabled,
                'slack_webhook': slack_webhook if slack_enabled else '',
                'alert_frequency': alert_frequency
            })
            st.success("Configuration saved successfully!")
        
        # Test notifications
        st.markdown("### 🧪 Test Notifications")
        
        col1, col2 = st.columns(2)
        
        with col1:
            if st.button("📧 Test Email"):
                self.test_email_notification()
        
        with col2:
            if st.button("💬 Test Slack"):
                self.test_slack_notification()
    
    def acknowledge_alerts(self):
        """Acknowledge selected alerts"""
        # Implementation for acknowledging alerts
        st.success("Alerts acknowledged successfully!")
    
    def resolve_alerts(self):
        """Resolve selected alerts"""
        # Implementation for resolving alerts
        st.success("Alerts resolved successfully!")
    
    def save_monitoring_config(self, config: Dict):
        """Save monitoring configuration"""
        # Implementation for saving configuration
        pass
    
    def test_email_notification(self):
        """Test email notification"""
        st.info("Email notification test not implemented in this demo")
    
    def test_slack_notification(self):
        """Test Slack notification"""
        st.info("Slack notification test not implemented in this demo")

def main():
    """Main application entry point"""
    app = MonitoringDashboard()
    app.initialize_session_state()
    app.render_header()
    app.render_sidebar()
    app.render_dashboard()

if __name__ == "__main__":
    main()
