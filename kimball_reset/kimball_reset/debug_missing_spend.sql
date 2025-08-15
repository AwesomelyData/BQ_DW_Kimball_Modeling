-- =====================================================
-- DEBUG: Find Missing FB Spend Records
-- Compare base table vs our fact table to find gaps
-- =====================================================

-- 1) Check total spend in base enhanced table vs our fact
WITH base_spend AS (
  SELECT 
    SUM(SAFE_CAST(spend AS FLOAT64)) AS base_total_spend,
    COUNT(*) AS base_records,
    COUNT(DISTINCT date) AS base_days,
    MIN(date) AS base_min_date,
    MAX(date) AS base_max_date
  FROM `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5_2`
  WHERE date >= '2025-08-01' AND date <= '2025-08-14'
),
fact_spend AS (
  SELECT 
    SUM(spend_usd) AS fact_total_spend,
    COUNT(*) AS fact_records,
    COUNT(DISTINCT date_key) AS fact_days,
    MIN(date_key) AS fact_min_date,
    MAX(date_key) AS fact_max_date
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_fb_spend_daily`
  WHERE date_key >= '2025-08-01' AND date_key <= '2025-08-14'
)
SELECT 
  'SPEND COMPARISON' AS check_type,
  base_total_spend,
  fact_total_spend,
  base_total_spend - fact_total_spend AS missing_spend,
  base_records,
  fact_records,
  base_records - fact_records AS missing_records,
  base_days,
  fact_days
FROM base_spend, fact_spend

UNION ALL

-- 2) Find records that exist in base but not in fact (filters that exclude)
SELECT 
  'EXCLUDED RECORDS' AS check_type,
  SUM(SAFE_CAST(spend AS FLOAT64)) AS excluded_spend,
  0 AS fact_total_spend,
  0 AS missing_spend,
  COUNT(*) AS excluded_records,
  0 AS fact_records,
  0 AS missing_records,
  0 AS base_days,
  0 AS fact_days
FROM `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5_2`
WHERE date >= '2025-08-01' AND date <= '2025-08-14'
  AND (
    date IS NULL  -- These would be excluded by our fact table filters
    OR SAFE_CAST(spend AS FLOAT64) <= 0
    OR SAFE_CAST(spend AS FLOAT64) IS NULL
  )

UNION ALL

-- 3) Check NULL vs non-NULL enhanced_destination_slug impact
SELECT 
  CASE 
    WHEN enhanced_destination_slug IS NULL OR enhanced_destination_slug = '' 
    THEN 'NULL_LP_SPEND' 
    ELSE 'HAS_LP_SPEND' 
  END AS check_type,
  SUM(SAFE_CAST(spend AS FLOAT64)) AS spend_amount,
  0, 0,
  COUNT(*) AS record_count,
  0, 0, 0, 0
FROM `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5_2`
WHERE date >= '2025-08-01' AND date <= '2025-08-14'
  AND date IS NOT NULL 
  AND SAFE_CAST(spend AS FLOAT64) > 0
GROUP BY 1

ORDER BY 1;
