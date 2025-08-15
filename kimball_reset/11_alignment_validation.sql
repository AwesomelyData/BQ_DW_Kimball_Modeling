-- =====================================================
-- ALIGNMENT VALIDATION QUERIES
-- Verify spend and revenue data alignment
-- =====================================================

-- ============= SOURCE MAPPING VALIDATION =============
-- Check 1: How well does the source mapper work?
SELECT
  'Source Mapping Effectiveness' AS check_type,
  raw_sources.total_raw_sources,
  mapped_sources.total_mapped_sources,
  ROUND(100.0 * mapped_sources.total_mapped_sources / raw_sources.total_raw_sources, 1) AS mapping_success_pct
FROM (
  SELECT COUNT(DISTINCT mainattribution.source) AS total_raw_sources
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase`
  WHERE mainattribution.source IS NOT NULL
) raw_sources
CROSS JOIN (
  SELECT COUNT(DISTINCT `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(mainattribution.source, landing_page_path)) AS total_mapped_sources
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase`
  WHERE `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(mainattribution.source, landing_page_path) IS NOT NULL
) mapped_sources;


-- ============= GRAIN ALIGNMENT ANALYSIS =============
-- Check 2: How much data aligns at different grain levels?
WITH 
spend_grain AS (
  SELECT DISTINCT date_key, lp_key, source_key, campaign_key 
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_fb_spend_daily`
),
revenue_grain AS (
  SELECT DISTINCT date_key, lp_key, source_key, campaign_key 
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
)
SELECT 
  'Full Grain (date+lp+source+term)' AS alignment_level,
  COUNT(*) AS aligned_records
FROM spend_grain s
INNER JOIN revenue_grain r USING (date_key, lp_key, source_key, campaign_key)

UNION ALL

SELECT 
  'Date+LP+Source Level',
  COUNT(DISTINCT CONCAT(s.date_key, '-', s.lp_key, '-', s.source_key))
FROM spend_grain s
INNER JOIN revenue_grain r USING (date_key, lp_key, source_key)

UNION ALL

SELECT 
  'Date+LP Level',
  COUNT(DISTINCT CONCAT(s.date_key, '-', s.lp_key))
FROM spend_grain s
INNER JOIN revenue_grain r USING (date_key, lp_key)

UNION ALL

SELECT 
  'Date Level Only',
  COUNT(DISTINCT s.date_key)
FROM spend_grain s
INNER JOIN revenue_grain r USING (date_key);


-- ============= SOURCE DISTRIBUTION COMPARISON =============
-- Check 3: Compare source distributions between spend and revenue
WITH spend_sources AS (
  SELECT 
    ds.source_norm,
    SUM(s.spend_usd) AS total_spend,
    COUNT(DISTINCT s.date_key) AS spend_days,
    COUNT(*) AS spend_records
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_fb_spend_daily` s
  LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_source` ds ON s.source_key = ds.source_key
  WHERE s.date_key >= CURRENT_DATE() - 14  -- Last 2 weeks
  GROUP BY 1
),
revenue_sources AS (
  SELECT 
    ds.source_norm,
    SUM(r.revenue_usd) AS total_revenue,
    SUM(r.units) AS total_orders,
    COUNT(DISTINCT r.date_key) AS revenue_days,
    COUNT(*) AS revenue_records
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily` r
  LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_source` ds ON r.source_key = ds.source_key
  WHERE r.date_key >= CURRENT_DATE() - 14  -- Last 2 weeks
  GROUP BY 1
)
SELECT
  COALESCE(s.source_norm, r.source_norm, '(unknown)') AS source_norm,
  COALESCE(s.total_spend, 0) AS spend_usd,
  COALESCE(r.total_revenue, 0) AS revenue_usd,
  COALESCE(r.total_orders, 0) AS orders,
  COALESCE(s.spend_records, 0) AS spend_records,
  COALESCE(r.revenue_records, 0) AS revenue_records,
  CASE 
    WHEN s.source_norm IS NOT NULL AND r.source_norm IS NOT NULL THEN '✅ Both'
    WHEN s.source_norm IS NOT NULL THEN '🟡 Spend Only'
    WHEN r.source_norm IS NOT NULL THEN '🔴 Revenue Only'
    ELSE '❓ Neither'
  END AS alignment_status,
  SAFE_DIVIDE(COALESCE(r.total_revenue, 0), NULLIF(COALESCE(s.total_spend, 0), 0)) AS roas
FROM spend_sources s
FULL JOIN revenue_sources r USING (source_norm)
ORDER BY COALESCE(s.total_spend, 0) + COALESCE(r.total_revenue, 0) DESC;


-- ============= TEMPORAL ALIGNMENT =============
-- Check 4: Daily alignment patterns (last 30 days)
WITH daily_summary AS (
  SELECT
    date_key,
    SUM(spend_usd) AS daily_spend,
    SUM(revenue_usd) AS daily_revenue,
    SUM(orders) AS daily_orders,
    COUNT(DISTINCT CASE WHEN spend_usd > 0 THEN CONCAT(lp_key, '-', source_key) END) AS spend_combinations,
    COUNT(DISTINCT CASE WHEN revenue_usd > 0 THEN CONCAT(lp_key, '-', source_key) END) AS revenue_combinations
  FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_fb_lp_day_unified`
  WHERE date_key >= CURRENT_DATE() - 30
  GROUP BY 1
)
SELECT
  date_key,
  daily_spend,
  daily_revenue,
  daily_orders,
  spend_combinations,
  revenue_combinations,
  ROUND(SAFE_DIVIDE(daily_revenue, NULLIF(daily_spend, 0)), 2) AS daily_roas,
  CASE 
    WHEN daily_spend > 0 AND daily_revenue > 0 THEN '✅ Both'
    WHEN daily_spend > 0 THEN '🟡 Spend Only' 
    WHEN daily_revenue > 0 THEN '🔴 Revenue Only'
    ELSE '⚪ Neither'
  END AS data_status
FROM daily_summary
ORDER BY date_key DESC;


-- ============= LANDING PAGE ALIGNMENT =============
-- Check 5: Which landing pages have both spend and revenue?
WITH lp_summary AS (
  SELECT
    landing_page_canonical,
    lp_category,
    SUM(spend_usd) AS total_spend,
    SUM(revenue_usd) AS total_revenue,
    SUM(orders) AS total_orders,
    COUNT(DISTINCT CASE WHEN spend_usd > 0 THEN date_key END) AS spend_days,
    COUNT(DISTINCT CASE WHEN revenue_usd > 0 THEN date_key END) AS revenue_days
  FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_fb_lp_day_unified`
  WHERE date_key >= CURRENT_DATE() - 30
    AND landing_page_canonical != '(unknown)'
  GROUP BY 1,2
)
SELECT
  landing_page_canonical,
  lp_category,
  total_spend,
  total_revenue,
  total_orders,
  spend_days,
  revenue_days,
  CASE 
    WHEN total_spend > 0 AND total_revenue > 0 THEN '✅ Full Coverage'
    WHEN total_spend > 0 THEN '🟡 Spend Only'
    WHEN total_revenue > 0 THEN '🔴 Revenue Only'
    ELSE '⚪ No Data'
  END AS coverage_status,
  ROUND(SAFE_DIVIDE(total_revenue, NULLIF(total_spend, 0)), 2) AS roas
FROM lp_summary
WHERE total_spend > 100 OR total_revenue > 100  -- Min threshold filter
ORDER BY total_spend + total_revenue DESC
LIMIT 25;


-- ============= UNKNOWN RATES AFTER SOURCE MAPPING =============
-- Check 6: How much data is still unmapped?
SELECT
  'Spend Unknown Rates' AS data_type,
  COUNT(*) AS total_records,
  COUNTIF(source_key = 0) AS unknown_source,
  COUNTIF(lp_key = 0) AS unknown_lp,
  COUNTIF(campaign_key = 0) AS unknown_term,
  ROUND(100.0 * COUNTIF(source_key = 0) / COUNT(*), 1) AS pct_unknown_source,
  ROUND(100.0 * COUNTIF(lp_key = 0) / COUNT(*), 1) AS pct_unknown_lp,
  ROUND(100.0 * COUNTIF(campaign_key = 0) / COUNT(*), 1) AS pct_unknown_term
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_fb_spend_daily`

UNION ALL

SELECT
  'Revenue Unknown Rates',
  COUNT(*),
  COUNTIF(source_key = 0),
  COUNTIF(lp_key = 0), 
  COUNTIF(campaign_key = 0),
  ROUND(100.0 * COUNTIF(source_key = 0) / COUNT(*), 1),
  ROUND(100.0 * COUNTIF(lp_key = 0) / COUNT(*), 1),
  ROUND(100.0 * COUNTIF(campaign_key = 0) / COUNT(*), 1)
FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`;


-- ============= ROAS DISTRIBUTION ANALYSIS =============
-- Check 7: ROAS distribution to identify outliers
WITH roas_analysis AS (
  SELECT
    date_key,
    landing_page_canonical,
    source_norm,
    spend_usd,
    revenue_usd,
    orders,
    SAFE_DIVIDE(revenue_usd, NULLIF(spend_usd, 0)) AS roas
  FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_fb_lp_day_unified`
  WHERE date_key >= CURRENT_DATE() - 30
    AND spend_usd > 0
    AND revenue_usd > 0
)
SELECT
  'ROAS Distribution' AS metric,
  COUNT(*) AS records_with_roas,
  ROUND(MIN(roas), 2) AS min_roas,
  ROUND(APPROX_QUANTILES(roas, 100)[OFFSET(25)], 2) AS p25_roas,
  ROUND(APPROX_QUANTILES(roas, 100)[OFFSET(50)], 2) AS median_roas,
  ROUND(APPROX_QUANTILES(roas, 100)[OFFSET(75)], 2) AS p75_roas,
  ROUND(MAX(roas), 2) AS max_roas,
  ROUND(AVG(roas), 2) AS avg_roas,
  COUNTIF(roas > 10) AS extreme_high_roas,
  COUNTIF(roas < 0.1) AS extreme_low_roas
FROM roas_analysis;
