-- =====================================================
-- SANITY CHECKS AND DATA QUALITY VALIDATION
-- Run these queries to validate the Kimball implementation
-- =====================================================

-- ============= GRAIN VALIDATION =============
-- Check 1: Each fact row should be unique grain (no fanout)
SELECT 
  'fact_orders_daily' AS table_name,
  COUNT(*) AS total_rows,
  COUNT(DISTINCT CONCAT(date_key, '-', lp_key, '-', source_key, '-', term_key)) AS unique_grain_combinations,
  COUNT(*) - COUNT(DISTINCT CONCAT(date_key, '-', lp_key, '-', source_key, '-', term_key)) AS duplicate_grains
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`

UNION ALL

SELECT 
  'fact_pageviews_daily' AS table_name,
  COUNT(*) AS total_rows,
  COUNT(DISTINCT CONCAT(date_key, '-', lp_key, '-', source_key, '-', term_key, '-', view_type)) AS unique_grain_combinations,
  COUNT(*) - COUNT(DISTINCT CONCAT(date_key, '-', lp_key, '-', source_key, '-', term_key, '-', view_type)) AS duplicate_grains
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`;


-- ============= CANONICALIZATION EFFECTIVENESS =============
-- Check 2: How much did canonicalization collapse LP variants?
WITH raw_paths AS (
  SELECT DISTINCT landing_page_path
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase`
  WHERE landing_page_path IS NOT NULL
  
  UNION DISTINCT
  
  SELECT DISTINCT landing_page_path  
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_advpageview`
  WHERE landing_page_path IS NOT NULL
)
SELECT
  'Landing Page Canonicalization' AS check_type,
  COUNT(*) AS distinct_raw_paths,
  COUNT(DISTINCT `arei-facebook-data.AWSLY_SILVER_DATA._lp_norm`(landing_page_path)) AS distinct_normalized,
  COUNT(DISTINCT `arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(landing_page_path)) AS distinct_canonical,
  ROUND(100.0 * (1 - COUNT(DISTINCT `arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(landing_page_path)) / COUNT(*)), 2) AS pct_reduction
FROM raw_paths;


-- ============= UNKNOWN RATES =============  
-- Check 3: What percentage of data maps to "Unknown" buckets?
SELECT
  'Orders Unknown Rates' AS check_type,
  COUNT(*) AS total_rows,
  COUNTIF(lp_key = 0) AS unknown_lp,
  COUNTIF(source_key = 0) AS unknown_source,
  COUNTIF(term_key = 0) AS unknown_term,
  ROUND(100.0 * COUNTIF(lp_key = 0) / COUNT(*), 2) AS pct_unknown_lp,
  ROUND(100.0 * COUNTIF(source_key = 0) / COUNT(*), 2) AS pct_unknown_source,
  ROUND(100.0 * COUNTIF(term_key = 0) / COUNT(*), 2) AS pct_unknown_term
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`

UNION ALL

SELECT
  'Pageviews Unknown Rates' AS check_type,
  COUNT(*) AS total_rows,
  COUNTIF(lp_key = 0) AS unknown_lp,
  COUNTIF(source_key = 0) AS unknown_source,
  COUNTIF(term_key = 0) AS unknown_term,
  ROUND(100.0 * COUNTIF(lp_key = 0) / COUNT(*), 2) AS pct_unknown_lp,
  ROUND(100.0 * COUNTIF(source_key = 0) / COUNT(*), 2) AS pct_unknown_source,
  ROUND(100.0 * COUNTIF(term_key = 0) / COUNT(*), 2) AS pct_unknown_term
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`;


-- ============= REFERENTIAL INTEGRITY =============
-- Check 4: All fact table keys should exist in dimensions
SELECT 
  'Missing Date Keys' AS integrity_check,
  COUNT(*) AS violations
FROM (
  SELECT DISTINCT date_key FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
  UNION DISTINCT
  SELECT DISTINCT date_key FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`
) f
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_date` d ON f.date_key = d.date_key
WHERE d.date_key IS NULL

UNION ALL

SELECT 
  'Missing LP Keys' AS integrity_check,
  COUNT(*) AS violations  
FROM (
  SELECT DISTINCT lp_key FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
  UNION DISTINCT
  SELECT DISTINCT lp_key FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`
) f
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_landing_page` d ON f.lp_key = d.lp_key
WHERE d.lp_key IS NULL

UNION ALL

SELECT 
  'Missing Source Keys' AS integrity_check,
  COUNT(*) AS violations
FROM (
  SELECT DISTINCT source_key FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
  UNION DISTINCT
  SELECT DISTINCT source_key FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`
) f
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_source` d ON f.source_key = d.source_key
WHERE d.source_key IS NULL

UNION ALL

SELECT 
  'Missing Term Keys' AS integrity_check,
  COUNT(*) AS violations
FROM (
  SELECT DISTINCT term_key FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
  UNION DISTINCT
  SELECT DISTINCT term_key FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`
) f
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_term` d ON f.term_key = d.term_key
WHERE d.term_key IS NULL;


-- ============= DATA VOLUME AND FRESHNESS =============
-- Check 5: Data volume and date range validation
SELECT
  'Orders Volume Check' AS metric_type,
  MIN(date_key) AS earliest_date,
  MAX(date_key) AS latest_date,
  COUNT(DISTINCT date_key) AS days_with_data,
  SUM(units) AS total_units,
  SUM(revenue_usd) AS total_revenue,
  COUNT(*) AS fact_rows
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`

UNION ALL

SELECT
  'Pageviews Volume Check' AS metric_type,
  MIN(date_key) AS earliest_date,
  MAX(date_key) AS latest_date,
  COUNT(DISTINCT date_key) AS days_with_data,
  SUM(views) AS total_views,
  0 AS total_revenue,
  COUNT(*) AS fact_rows
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`;


-- ============= BUSINESS LOGIC VALIDATION =============
-- Check 6: Business metrics make sense
SELECT
  'Revenue Validation' AS check_type,
  COUNT(*) AS total_rows,
  COUNTIF(revenue_usd < 0) AS negative_revenue,
  COUNTIF(revenue_usd = 0) AS zero_revenue,
  COUNTIF(revenue_usd > 10000) AS high_revenue_transactions,
  ROUND(AVG(revenue_usd), 2) AS avg_revenue,
  ROUND(APPROX_QUANTILES(revenue_usd, 100)[OFFSET(50)], 2) AS median_revenue,
  ROUND(MAX(revenue_usd), 2) AS max_revenue
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
WHERE revenue_usd > 0;


-- ============= DIMENSION COMPLETENESS =============
-- Check 7: Dimension table completeness
SELECT 'dim_date' AS dimension, COUNT(*) AS rows FROM `arei-facebook-data.AWSLY_SILVER_DATA.dim_date`
UNION ALL SELECT 'dim_landing_page' AS dimension, COUNT(*) AS rows FROM `arei-facebook-data.AWSLY_SILVER_DATA.dim_landing_page` 
UNION ALL SELECT 'dim_source' AS dimension, COUNT(*) AS rows FROM `arei-facebook-data.AWSLY_SILVER_DATA.dim_source`
UNION ALL SELECT 'dim_term' AS dimension, COUNT(*) AS rows FROM `arei-facebook-data.AWSLY_SILVER_DATA.dim_term`;


-- ============= RECENT DATA CHECK =============
-- Check 8: Make sure we have recent data
SELECT
  'Recent Data Check' AS check_type,
  CASE 
    WHEN MAX(date_key) >= CURRENT_DATE() - 3 THEN 'PASS - Recent data available'
    WHEN MAX(date_key) >= CURRENT_DATE() - 7 THEN 'WARNING - Data is 3-7 days old' 
    ELSE 'FAIL - Data is over 7 days old'
  END AS status,
  MAX(date_key) AS latest_data_date,
  DATE_DIFF(CURRENT_DATE(), MAX(date_key), DAY) AS days_behind
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`;


-- ============= SAMPLE DATA PREVIEW =============
-- Check 9: Preview of actual data for manual validation
SELECT 
  'Sample Orders Data' AS preview_type,
  date_key,
  dl.lp_path_canon,
  ds.source_norm,
  dt.term_norm,
  revenue_usd,
  units,
  core_units,
  bump_units,
  oto_units
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily` f
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_landing_page` dl ON f.lp_key = dl.lp_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_source` ds ON f.source_key = ds.source_key  
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_term` dt ON f.term_key = dt.term_key
WHERE date_key >= CURRENT_DATE() - 7
ORDER BY date_key DESC, revenue_usd DESC
LIMIT 10;
