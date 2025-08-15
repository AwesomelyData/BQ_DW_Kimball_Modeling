#!/bin/bash

# =====================================================
# Kimball AnyTrack Data Warehouse Deployment Script
# =====================================================

set -e  # Exit on any error

# Configuration
PROJECT_ID="arei-facebook-data"
DATASET_SILVER="AWSLY_SILVER_DATA"
DATASET_GOLD="AWSLY_GOLD_DATA"
SCRIPT_DIR="kimball_reset"

echo "🚀 Starting Kimball AnyTrack Data Warehouse Deployment"
echo "Project: $PROJECT_ID"
echo "Silver Dataset: $DATASET_SILVER"
echo "Gold Dataset: $DATASET_GOLD"
echo ""

# Function to run SQL file with error handling
run_sql() {
    local file="$SCRIPT_DIR/$1"
    local description=$2
    
    echo "📋 $description"
    echo "   Running: $file"
    
    if bq query --use_legacy_sql=false --project_id=$PROJECT_ID < "$file"; then
        echo "   ✅ SUCCESS: $file completed"
    else
        echo "   ❌ FAILED: $file failed to execute"
        exit 1
    fi
    echo ""
}

# Check if bq CLI is available
if ! command -v bq &> /dev/null; then
    echo "❌ ERROR: Google Cloud BigQuery CLI (bq) is not installed or not in PATH"
    echo "Please install the Google Cloud SDK and authenticate with 'gcloud auth login'"
    exit 1
fi

# Verify authentication
echo "🔐 Checking BigQuery authentication..."
if ! bq ls --project_id=$PROJECT_ID > /dev/null 2>&1; then
    echo "❌ ERROR: Not authenticated or insufficient permissions for project $PROJECT_ID"
    echo "Please run 'gcloud auth login' and ensure you have BigQuery permissions"
    exit 1
fi
echo "✅ Authentication verified"
echo ""

# Create datasets if they don't exist
echo "📁 Ensuring datasets exist..."
bq mk --dataset --project_id=$PROJECT_ID $DATASET_SILVER 2>/dev/null || echo "   Dataset $DATASET_SILVER already exists"
bq mk --dataset --project_id=$PROJECT_ID $DATASET_GOLD 2>/dev/null || echo "   Dataset $DATASET_GOLD already exists"
echo ""

# Deploy in order
echo "🏗️  Deploying Kimball Data Warehouse Components"
echo "================================================"

# 1. Shared Functions
run_sql "00_shared_functions.sql" "1/12 Creating shared normalization functions (UDFs)"

# 2. Fact Tables
run_sql "01_fact_orders_daily.sql" "2/12 Building fact_orders_daily table"
run_sql "01b_fact_fb_spend_daily.sql" "3/12 Building fact_fb_spend_daily table"
run_sql "02_fact_pageviews_daily.sql" "4/12 Building fact_pageviews_daily table"

# 3. Dimension Tables  
run_sql "03_dim_date.sql" "5/12 Creating dim_date dimension"
run_sql "04_dim_landing_page.sql" "6/12 Creating dim_landing_page dimension"
run_sql "05_dim_source.sql" "7/12 Creating dim_source dimension"
run_sql "06_dim_term.sql" "8/12 Creating dim_term dimension"

# 4. Gold Marts
run_sql "07_gold_mart_orders.sql" "9/12 Creating gold mart views (orders)"
run_sql "08_gold_mart_pageviews.sql" "10/12 Creating gold mart views (pageviews)"
run_sql "09_gold_mart_combined.sql" "11/12 Creating gold mart views (combined)"
run_sql "10_gold_mart_fb_unified.sql" "12/12 Creating unified FB spend+revenue mart"

echo "🎉 DEPLOYMENT COMPLETE!"
echo ""
echo "📊 Data Warehouse Summary:"
echo "   Silver Tables: 7 (3 facts + 4 dimensions)"
echo "   Gold Views: 4 (orders, pageviews, combined, unified FB)"
echo "   Project: $PROJECT_ID"
echo ""
echo "🔍 Next Steps:"
echo "   1. Run validation: bq query < $SCRIPT_DIR/10_sanity_checks.sql"
echo "   2. Check alignment: bq query < $SCRIPT_DIR/11_alignment_validation.sql"
echo "   3. Test queries: bq query < $SCRIPT_DIR/12_example_queries.sql"
echo "   4. Connect to BI tool using unified mart"
echo "   5. Schedule daily refreshes for fact tables"
echo ""
echo "📚 Documentation:"
echo "   - Deployment guide: $SCRIPT_DIR/11_deploy_order.md"
echo "   - Example queries: $SCRIPT_DIR/12_example_queries.sql"
echo "   - Validation checks: $SCRIPT_DIR/10_sanity_checks.sql"