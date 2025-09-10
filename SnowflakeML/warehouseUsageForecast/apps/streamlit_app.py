"""
Streamlit Application for Snowflake Warehouse Credit Usage Forecasting
Phase 3: Production Deployment - Interactive Dashboard

This Streamlit app provides an interactive interface for:
- Warehouse credit usage forecasting
- Model performance monitoring
- Historical data analysis
- Prediction visualization and export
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

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Page configuration
st.set_page_config(
    page_title="Warehouse Credit Usage Forecasting",
    page_icon="📊",
    layout="wide",
    initial_sidebar_state="expanded"
)

# Custom CSS for better styling
st.markdown("""
<style>
    .main-header {
        font-size: 2.5rem;
        font-weight: bold;
        color: #1f77b4;
        text-align: center;
        margin-bottom: 2rem;
    }
    .metric-card {
        background-color: #f0f2f6;
        padding: 1rem;
        border-radius: 0.5rem;
        border-left: 4px solid #1f77b4;
    }
    .success-metric {
        border-left-color: #28a745;
    }
    .warning-metric {
        border-left-color: #ffc107;
    }
    .danger-metric {
        border-left-color: #dc3545;
    }
    .sidebar .sidebar-content {
        background-color: #f8f9fa;
    }
</style>
""", unsafe_allow_html=True)

class SnowflakeConnection:
    """Snowflake connection manager"""
    
    def __init__(self):
        self.connection = None
    
    def connect(self, user: str, password: str, account: str, warehouse: str, database: str, schema: str):
        """Establish Snowflake connection"""
        try:
            self.connection = snowflake.connector.connect(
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
            cursor = self.connection.cursor(DictCursor)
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
    
    def close(self):
        """Close connection"""
        if self.connection:
            self.connection.close()

class WarehouseForecastApp:
    """Main Streamlit application class"""
    
    def __init__(self):
        self.sf_conn = SnowflakeConnection()
        self.warehouses = []
        self.models = []
        self.current_warehouse = None
        self.current_model = None
    
    def initialize_session_state(self):
        """Initialize session state variables"""
        if 'authenticated' not in st.session_state:
            st.session_state.authenticated = False
        if 'warehouses' not in st.session_state:
            st.session_state.warehouses = []
        if 'models' not in st.session_state:
            st.session_state.models = []
        if 'predictions' not in st.session_state:
            st.session_state.predictions = pd.DataFrame()
        if 'historical_data' not in st.session_state:
            st.session_state.historical_data = pd.DataFrame()
    
    def render_header(self):
        """Render application header"""
        st.markdown('<h1 class="main-header">📊 Warehouse Credit Usage Forecasting</h1>', unsafe_allow_html=True)
        st.markdown("---")
    
    def render_sidebar(self):
        """Render sidebar with navigation and controls"""
        with st.sidebar:
            st.markdown("## 🔐 Authentication")
            
            # Connection form
            with st.form("connection_form"):
                st.markdown("### Snowflake Connection")
                user = st.text_input("Username", value="")
                password = st.text_input("Password", type="password", value="")
                account = st.text_input("Account", value="")
                warehouse = st.text_input("Warehouse", value="COMPUTE_WH")
                database = st.text_input("Database", value="WAREHOUSE_FORECAST_PROD")
                schema = st.text_input("Schema", value="SERVING")
                
                connect_button = st.form_submit_button("Connect", type="primary")
                
                if connect_button:
                    if self.sf_conn.connect(user, password, account, warehouse, database, schema):
                        st.session_state.authenticated = True
                        st.success("✅ Connected successfully!")
                        self.load_warehouses()
                        self.load_models()
                    else:
                        st.session_state.authenticated = False
            
            if st.session_state.authenticated:
                st.markdown("## 🏢 Warehouse Selection")
                self.warehouses = st.session_state.warehouses
                if self.warehouses:
                    self.current_warehouse = st.selectbox(
                        "Select Warehouse",
                        options=[w['WAREHOUSE_NAME'] for w in self.warehouses],
                        index=0
                    )
                
                st.markdown("## 🤖 Model Selection")
                self.models = st.session_state.models
                if self.models:
                    self.current_model = st.selectbox(
                        "Select Model",
                        options=[m['MODEL_TYPE'] for m in self.models],
                        index=0
                    )
                
                st.markdown("## ⚙️ Forecast Settings")
                forecast_horizon = st.slider(
                    "Forecast Horizon (days)",
                    min_value=1,
                    max_value=365,
                    value=30,
                    step=1
                )
                
                confidence_level = st.slider(
                    "Confidence Level",
                    min_value=0.80,
                    max_value=0.99,
                    value=0.95,
                    step=0.01
                )
                
                use_cache = st.checkbox("Use Cache", value=True)
                
                st.markdown("## 🎯 Actions")
                if st.button("Generate Forecast", type="primary"):
                    self.generate_forecast(forecast_horizon, confidence_level, use_cache)
                
                if st.button("Load Historical Data"):
                    self.load_historical_data()
                
                if st.button("View Model Performance"):
                    self.load_model_performance()
    
    def load_warehouses(self):
        """Load available warehouses"""
        query = """
        SELECT DISTINCT warehouse_name
        FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS
        ORDER BY warehouse_name
        """
        df = self.sf_conn.execute_query(query)
        st.session_state.warehouses = df.to_dict('records')
    
    def load_models(self):
        """Load available models"""
        query = """
        SELECT DISTINCT model_type
        FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS
        ORDER BY model_type
        """
        df = self.sf_conn.execute_query(query)
        st.session_state.models = df.to_dict('records')
    
    def generate_forecast(self, horizon: int, confidence: float, use_cache: bool):
        """Generate forecast predictions"""
        if not self.current_warehouse or not self.current_model:
            st.error("Please select both warehouse and model")
            return
        
        with st.spinner("Generating forecast..."):
            # Call the serving procedure
            query = """
            CALL WAREHOUSE_FORECAST_PROD.SERVING.serve_predictions(?, ?, ?, ?)
            """
            params = [self.current_warehouse, self.current_model, horizon, use_cache]
            
            result = self.sf_conn.execute_query(query, params)
            
            if not result.empty:
                # Get the latest predictions
                predictions_query = """
                SELECT 
                    forecast_date,
                    predicted_credits,
                    confidence_lower,
                    confidence_upper,
                    model_name
                FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_RESPONSES
                WHERE warehouse_name = ?
                  AND model_name LIKE ?
                ORDER BY forecast_date
                """
                params = [self.current_warehouse, f'%{self.current_model}%']
                
                predictions_df = self.sf_conn.execute_query(predictions_query, params)
                st.session_state.predictions = predictions_df
                
                st.success(f"✅ Forecast generated successfully for {self.current_warehouse}")
            else:
                st.error("Failed to generate forecast")
    
    def load_historical_data(self):
        """Load historical credit usage data"""
        if not self.current_warehouse:
            st.error("Please select a warehouse")
            return
        
        with st.spinner("Loading historical data..."):
            query = """
            SELECT 
                date,
                total_credits_used,
                total_queries,
                avg_utilization,
                efficiency_ratio
            FROM WAREHOUSE_FORECAST_DB.FEATURES.WAREHOUSE_DAILY_FEATURES
            WHERE warehouse_name = ?
              AND date >= DATEADD('day', -365, CURRENT_DATE())
            ORDER BY date
            """
            params = [self.current_warehouse]
            
            df = self.sf_conn.execute_query(query, params)
            st.session_state.historical_data = df
            
            if not df.empty:
                st.success(f"✅ Historical data loaded for {self.current_warehouse}")
            else:
                st.warning("No historical data found")
    
    def load_model_performance(self):
        """Load model performance metrics"""
        if not self.current_warehouse or not self.current_model:
            st.error("Please select both warehouse and model")
            return
        
        with st.spinner("Loading model performance..."):
            query = """
            SELECT 
                model_type,
                AVG(mae) as avg_mae,
                AVG(rmse) as avg_rmse,
                AVG(mape) as avg_mape,
                AVG(r2) as avg_r2,
                AVG(directional_accuracy) as avg_directional_accuracy,
                COUNT(*) as evaluation_count,
                MAX(evaluation_date) as last_evaluation
            FROM WAREHOUSE_FORECAST_DB.MODELS.MODEL_EVALUATION_RESULTS
            WHERE warehouse_name = ?
              AND model_type = ?
            GROUP BY model_type
            """
            params = [self.current_warehouse, self.current_model]
            
            df = self.sf_conn.execute_query(query, params)
            
            if not df.empty:
                st.session_state.model_performance = df
                st.success(f"✅ Model performance loaded for {self.current_warehouse}")
            else:
                st.warning("No performance data found")
    
    def render_dashboard(self):
        """Render main dashboard"""
        if not st.session_state.authenticated:
            st.info("👆 Please connect to Snowflake using the sidebar to access the dashboard")
            return
        
        # Create tabs for different views
        tab1, tab2, tab3, tab4, tab5 = st.tabs([
            "📊 Forecast Dashboard", 
            "📈 Historical Analysis", 
            "🎯 Model Performance", 
            "🔍 Monitoring", 
            "📋 Data Export"
        ])
        
        with tab1:
            self.render_forecast_dashboard()
        
        with tab2:
            self.render_historical_analysis()
        
        with tab3:
            self.render_model_performance()
        
        with tab4:
            self.render_monitoring()
        
        with tab5:
            self.render_data_export()
    
    def render_forecast_dashboard(self):
        """Render forecast dashboard"""
        st.markdown("## 📊 Forecast Dashboard")
        
        if st.session_state.predictions.empty:
            st.info("👆 Generate a forecast using the sidebar to view predictions")
            return
        
        predictions = st.session_state.predictions
        
        # Summary metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            total_predicted = predictions['predicted_credits'].sum()
            st.metric(
                "Total Predicted Credits",
                f"{total_predicted:,.0f}",
                delta=None
            )
        
        with col2:
            avg_daily = predictions['predicted_credits'].mean()
            st.metric(
                "Average Daily Credits",
                f"{avg_daily:,.0f}",
                delta=None
            )
        
        with col3:
            max_daily = predictions['predicted_credits'].max()
            st.metric(
                "Peak Daily Credits",
                f"{max_daily:,.0f}",
                delta=None
            )
        
        with col4:
            forecast_days = len(predictions)
            st.metric(
                "Forecast Period",
                f"{forecast_days} days",
                delta=None
            )
        
        # Forecast visualization
        st.markdown("### 📈 Forecast Visualization")
        
        fig = go.Figure()
        
        # Add prediction line
        fig.add_trace(go.Scatter(
            x=predictions['forecast_date'],
            y=predictions['predicted_credits'],
            mode='lines+markers',
            name='Predicted Credits',
            line=dict(color='#1f77b4', width=3),
            marker=dict(size=6)
        ))
        
        # Add confidence interval
        fig.add_trace(go.Scatter(
            x=predictions['forecast_date'],
            y=predictions['confidence_upper'],
            mode='lines',
            name='Upper Confidence',
            line=dict(color='rgba(31, 119, 180, 0.3)', width=0),
            showlegend=False
        ))
        
        fig.add_trace(go.Scatter(
            x=predictions['forecast_date'],
            y=predictions['confidence_lower'],
            mode='lines',
            name='Confidence Interval',
            line=dict(color='rgba(31, 119, 180, 0.3)', width=0),
            fill='tonexty',
            fillcolor='rgba(31, 119, 180, 0.2)',
            showlegend=True
        ))
        
        fig.update_layout(
            title=f"Credit Usage Forecast - {self.current_warehouse}",
            xaxis_title="Date",
            yaxis_title="Credits",
            hovermode='x unified',
            height=500
        )
        
        st.plotly_chart(fig, use_container_width=True)
        
        # Forecast table
        st.markdown("### 📋 Forecast Details")
        st.dataframe(
            predictions,
            use_container_width=True,
            hide_index=True
        )
    
    def render_historical_analysis(self):
        """Render historical analysis"""
        st.markdown("## 📈 Historical Analysis")
        
        if st.session_state.historical_data.empty:
            st.info("👆 Load historical data using the sidebar to view analysis")
            return
        
        historical = st.session_state.historical_data
        
        # Summary metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            total_historical = historical['total_credits_used'].sum()
            st.metric(
                "Total Historical Credits",
                f"{total_historical:,.0f}",
                delta=None
            )
        
        with col2:
            avg_daily_historical = historical['total_credits_used'].mean()
            st.metric(
                "Average Daily Credits",
                f"{avg_daily_historical:,.0f}",
                delta=None
            )
        
        with col3:
            avg_utilization = historical['avg_utilization'].mean()
            st.metric(
                "Average Utilization",
                f"{avg_utilization:.1%}",
                delta=None
            )
        
        with col4:
            total_queries = historical['total_queries'].sum()
            st.metric(
                "Total Queries",
                f"{total_queries:,.0f}",
                delta=None
            )
        
        # Historical visualization
        st.markdown("### 📊 Historical Trends")
        
        fig = make_subplots(
            rows=2, cols=2,
            subplot_titles=('Credit Usage', 'Query Volume', 'Utilization', 'Efficiency'),
            specs=[[{"secondary_y": False}, {"secondary_y": False}],
                   [{"secondary_y": False}, {"secondary_y": False}]]
        )
        
        # Credit usage
        fig.add_trace(
            go.Scatter(
                x=historical['date'],
                y=historical['total_credits_used'],
                mode='lines',
                name='Credits Used',
                line=dict(color='#1f77b4')
            ),
            row=1, col=1
        )
        
        # Query volume
        fig.add_trace(
            go.Scatter(
                x=historical['date'],
                y=historical['total_queries'],
                mode='lines',
                name='Queries',
                line=dict(color='#ff7f0e')
            ),
            row=1, col=2
        )
        
        # Utilization
        fig.add_trace(
            go.Scatter(
                x=historical['date'],
                y=historical['avg_utilization'],
                mode='lines',
                name='Utilization',
                line=dict(color='#2ca02c')
            ),
            row=2, col=1
        )
        
        # Efficiency
        fig.add_trace(
            go.Scatter(
                x=historical['date'],
                y=historical['efficiency_ratio'],
                mode='lines',
                name='Efficiency',
                line=dict(color='#d62728')
            ),
            row=2, col=2
        )
        
        fig.update_layout(
            title=f"Historical Analysis - {self.current_warehouse}",
            height=600,
            showlegend=False
        )
        
        st.plotly_chart(fig, use_container_width=True)
        
        # Historical data table
        st.markdown("### 📋 Historical Data")
        st.dataframe(
            historical,
            use_container_width=True,
            hide_index=True
        )
    
    def render_model_performance(self):
        """Render model performance metrics"""
        st.markdown("## 🎯 Model Performance")
        
        if 'model_performance' not in st.session_state or st.session_state.model_performance.empty:
            st.info("👆 Load model performance using the sidebar to view metrics")
            return
        
        performance = st.session_state.model_performance.iloc[0]
        
        # Performance metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            st.metric(
                "Mean Absolute Error",
                f"{performance['avg_mae']:.2f}",
                delta=None
            )
        
        with col2:
            st.metric(
                "Root Mean Square Error",
                f"{performance['avg_rmse']:.2f}",
                delta=None
            )
        
        with col3:
            st.metric(
                "Mean Absolute Percentage Error",
                f"{performance['avg_mape']:.1f}%",
                delta=None
            )
        
        with col4:
            st.metric(
                "R-squared",
                f"{performance['avg_r2']:.3f}",
                delta=None
            )
        
        # Additional metrics
        col5, col6, col7, col8 = st.columns(4)
        
        with col5:
            st.metric(
                "Directional Accuracy",
                f"{performance['avg_directional_accuracy']:.1f}%",
                delta=None
            )
        
        with col6:
            st.metric(
                "Evaluation Count",
                f"{performance['evaluation_count']}",
                delta=None
            )
        
        with col7:
            st.metric(
                "Last Evaluation",
                f"{performance['last_evaluation'].strftime('%Y-%m-%d')}",
                delta=None
            )
        
        with col8:
            st.metric(
                "Model Type",
                f"{performance['model_type']}",
                delta=None
            )
        
        # Performance visualization
        st.markdown("### 📊 Performance Metrics")
        
        metrics = ['MAE', 'RMSE', 'MAPE', 'R²', 'Directional Accuracy']
        values = [
            performance['avg_mae'],
            performance['avg_rmse'],
            performance['avg_mape'],
            performance['avg_r2'] * 100,  # Convert to percentage
            performance['avg_directional_accuracy']
        ]
        
        fig = go.Figure(data=[
            go.Bar(
                x=metrics,
                y=values,
                marker_color=['#1f77b4', '#ff7f0e', '#2ca02c', '#d62728', '#9467bd']
            )
        ])
        
        fig.update_layout(
            title=f"Model Performance - {self.current_model}",
            xaxis_title="Metrics",
            yaxis_title="Values",
            height=400
        )
        
        st.plotly_chart(fig, use_container_width=True)
    
    def render_monitoring(self):
        """Render monitoring dashboard"""
        st.markdown("## 🔍 Monitoring Dashboard")
        
        # Load monitoring data
        with st.spinner("Loading monitoring data..."):
            # Recent requests
            requests_query = """
            SELECT 
                request_id,
                warehouse_name,
                model_type,
                prediction_horizon,
                request_timestamp,
                status,
                execution_time_ms,
                prediction_count
            FROM WAREHOUSE_FORECAST_PROD.SERVING.SERVING_REQUESTS
            WHERE request_timestamp >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
            ORDER BY request_timestamp DESC
            LIMIT 100
            """
            
            requests_df = self.sf_conn.execute_query(requests_query)
            
            # Recent metrics
            metrics_query = """
            SELECT 
                metric_name,
                metric_type,
                metric_value,
                metric_timestamp,
                warehouse_name,
                model_type
            FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_METRICS
            WHERE metric_timestamp >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
            ORDER BY metric_timestamp DESC
            LIMIT 100
            """
            
            metrics_df = self.sf_conn.execute_query(metrics_query)
            
            # Recent alerts
            alerts_query = """
            SELECT 
                alert_id,
                metric_name,
                alert_type,
                alert_severity,
                alert_message,
                metric_value,
                warehouse_name,
                model_type,
                alert_timestamp,
                acknowledged,
                resolved
            FROM WAREHOUSE_FORECAST_PROD.MONITORING.MONITORING_ALERTS
            WHERE alert_timestamp >= DATEADD('day', -7, CURRENT_TIMESTAMP())
            ORDER BY alert_timestamp DESC
            LIMIT 50
            """
            
            alerts_df = self.sf_conn.execute_query(alerts_query)
        
        # Monitoring summary
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            total_requests = len(requests_df)
            st.metric(
                "Total Requests (24h)",
                f"{total_requests}",
                delta=None
            )
        
        with col2:
            successful_requests = len(requests_df[requests_df['status'] == 'COMPLETED'])
            success_rate = (successful_requests / total_requests * 100) if total_requests > 0 else 0
            st.metric(
                "Success Rate",
                f"{success_rate:.1f}%",
                delta=None
            )
        
        with col3:
            avg_response_time = requests_df['execution_time_ms'].mean() if not requests_df.empty else 0
            st.metric(
                "Avg Response Time",
                f"{avg_response_time:.0f}ms",
                delta=None
            )
        
        with col4:
            active_alerts = len(alerts_df[alerts_df['resolved'] == False])
            st.metric(
                "Active Alerts",
                f"{active_alerts}",
                delta=None
            )
        
        # Recent requests
        st.markdown("### 📋 Recent Requests")
        if not requests_df.empty:
            st.dataframe(
                requests_df,
                use_container_width=True,
                hide_index=True
            )
        else:
            st.info("No recent requests found")
        
        # Recent alerts
        st.markdown("### 🚨 Recent Alerts")
        if not alerts_df.empty:
            st.dataframe(
                alerts_df,
                use_container_width=True,
                hide_index=True
            )
        else:
            st.info("No recent alerts found")
    
    def render_data_export(self):
        """Render data export functionality"""
        st.markdown("## 📋 Data Export")
        
        # Export options
        col1, col2 = st.columns(2)
        
        with col1:
            st.markdown("### 📊 Export Forecast Data")
            if not st.session_state.predictions.empty:
                csv_data = st.session_state.predictions.to_csv(index=False)
                st.download_button(
                    label="Download Forecast CSV",
                    data=csv_data,
                    file_name=f"forecast_{self.current_warehouse}_{datetime.now().strftime('%Y%m%d_%H%M%S')}.csv",
                    mime="text/csv"
                )
            else:
                st.info("No forecast data to export")
        
        with col2:
            st.markdown("### 📈 Export Historical Data")
            if not st.session_state.historical_data.empty:
                csv_data = st.session_state.historical_data.to_csv(index=False)
                st.download_button(
                    label="Download Historical CSV",
                    data=csv_data,
                    file_name=f"historical_{self.current_warehouse}_{datetime.now().strftime('%Y%m%d_%H%M%S')}.csv",
                    mime="text/csv"
                )
            else:
                st.info("No historical data to export")
        
        # Export configuration
        st.markdown("### ⚙️ Export Configuration")
        
        export_format = st.selectbox(
            "Export Format",
            options=["CSV", "JSON", "Excel"],
            index=0
        )
        
        include_metadata = st.checkbox("Include Metadata", value=True)
        
        if st.button("Generate Export Package"):
            st.info("Export package generation not implemented in this demo")

def main():
    """Main application entry point"""
    app = WarehouseForecastApp()
    app.initialize_session_state()
    app.render_header()
    app.render_sidebar()
    app.render_dashboard()

if __name__ == "__main__":
    main()
