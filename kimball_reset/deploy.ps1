# Kimball AnyTrack Data Warehouse Deployment Script

$PROJECT_ID = "arei-facebook-data"
$DATASET_SILVER = "AWSLY_SILVER_DATA"
$DATASET_GOLD = "AWSLY_GOLD_DATA"
$SCRIPT_DIR = "."

Write-Host "Starting Kimball AnyTrack Data Warehouse Deployment"
Write-Host "Project: $PROJECT_ID"
Write-Host "Silver Dataset: $DATASET_SILVER"
Write-Host "Gold Dataset: $DATASET_GOLD"
Write-Host ""

function Run-SQL($file, $description) {
    Write-Host "Running: $description"
    Write-Host "   File: $file"
    
    $content = Get-Content $file -Raw
    $result = $content | bq query --use_legacy_sql=false --project_id=$PROJECT_ID
    
    if ($LASTEXITCODE -eq 0) {
        Write-Host "   SUCCESS: $file completed" -ForegroundColor Green
    } else {
        Write-Host "   FAILED: $file failed to execute" -ForegroundColor Red
        exit 1
    }
    Write-Host ""
}

# Check if bq CLI is available
if (-not (Get-Command "bq" -ErrorAction SilentlyContinue)) {
    Write-Host "ERROR: Google Cloud BigQuery CLI (bq) is not installed" -ForegroundColor Red
    exit 1
}

# Verify authentication
Write-Host "Checking BigQuery authentication..."
try {
    bq ls --project_id=$PROJECT_ID | Out-Null
    Write-Host "Authentication verified" -ForegroundColor Green
} catch {
    Write-Host "ERROR: Not authenticated for project $PROJECT_ID" -ForegroundColor Red
    Write-Host "Please run 'gcloud auth login'"
    exit 1
}
Write-Host ""

# Create datasets if they don't exist
Write-Host "Ensuring datasets exist..."
bq mk --dataset --project_id=$PROJECT_ID $DATASET_SILVER 2>$null
bq mk --dataset --project_id=$PROJECT_ID $DATASET_GOLD 2>$null
Write-Host ""

# Deploy in order
Write-Host "Deploying Kimball Data Warehouse Components"
Write-Host "============================================="

Run-SQL "$SCRIPT_DIR/00_shared_functions.sql" "1/13 Creating shared functions"
Run-SQL "$SCRIPT_DIR/00b_enhanced_fb_spend_source.sql" "2/13 Creating enhanced FB spend source"
Run-SQL "$SCRIPT_DIR/01_fact_orders_daily.sql" "3/13 Building fact_orders_daily (FB-only)"
Run-SQL "$SCRIPT_DIR/01b_fact_fb_spend_daily.sql" "4/13 Building fact_fb_spend_daily (enhanced)"
Run-SQL "$SCRIPT_DIR/02_fact_pageviews_daily.sql" "5/13 Building fact_pageviews_daily (FB-only)"
Run-SQL "$SCRIPT_DIR/03_dim_date.sql" "6/13 Creating dim_date"
Run-SQL "$SCRIPT_DIR/04_dim_landing_page.sql" "7/13 Creating dim_landing_page"
Run-SQL "$SCRIPT_DIR/05_dim_source.sql" "8/13 Creating dim_source"
Run-SQL "$SCRIPT_DIR/06b_dim_campaign.sql" "9/13 Creating dim_campaign"
Run-SQL "$SCRIPT_DIR/07_gold_mart_orders.sql" "10/13 Creating gold mart orders"
Run-SQL "$SCRIPT_DIR/08_gold_mart_pageviews.sql" "11/13 Creating gold mart pageviews"
Run-SQL "$SCRIPT_DIR/09_gold_mart_combined.sql" "12/13 Creating gold mart combined"
Run-SQL "$SCRIPT_DIR/10_gold_mart_fb_unified.sql" "13/13 Creating unified FB mart"

Write-Host "DEPLOYMENT COMPLETE!" -ForegroundColor Green
Write-Host ""
Write-Host "Data Warehouse Summary:"
Write-Host "   Silver Tables: 8 (3 facts + 4 dimensions + 1 enhanced source)"
Write-Host "   Gold Views: 4 (orders, pageviews, combined, unified FB)"
Write-Host "   Revenue Filter: STRICT FB-ONLY (facebook/fb/ig/fbclid)"
Write-Host "   Spend Source: ENHANCED with dual URL enrichment"
Write-Host "   Project: $PROJECT_ID"
Write-Host ""
Write-Host "Next Steps:"
Write-Host "   1. Run validation: Get-Content ./10_sanity_checks.sql | bq query"
Write-Host "   2. Check alignment: Get-Content ./11_alignment_validation.sql | bq query"
Write-Host "   3. Test queries: Get-Content ./12_example_queries.sql | bq query"