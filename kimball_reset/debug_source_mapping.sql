-- =====================================================
-- DEBUG: Account ID Mapping Analysis
-- Run this to understand the new account ID mapping
-- =====================================================

-- Test the new account ID mapping function
SELECT 
  'Account ID Mapping Test' AS analysis_type,
  ads_account_id AS raw_account_id,
  `arei-facebook-data.AWSLY_SILVER_DATA._account_id_to_source`(ads_account_id) AS mapped_source,
  COUNT(*) AS record_count,
  SUM(SAFE_CAST(spend AS FLOAT64)) AS total_spend,
  COUNT(DISTINCT destination_slug) AS unique_slugs
FROM `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5`
WHERE date >= '2025-08-01'
  AND SAFE_CAST(spend AS FLOAT64) > 0
GROUP BY 1,2,3
ORDER BY total_spend DESC;

-- Check what revenue sources we need to map
SELECT 
  'Revenue Sources Needing Mapping' AS analysis_type,
  mainattribution.source AS source_name,
  `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(mainattribution.source, landing_page_path) AS mapped_source,
  COUNT(*) AS record_count,
  SUM(SAFE_CAST(eventvalue AS FLOAT64)) AS total_revenue,
  0 AS unique_slugs
FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase`
WHERE DATE(TIMESTAMP(eventtime), 'America/New_York') >= '2025-08-01'
  AND mainattribution.source IS NOT NULL
GROUP BY 1,2,3
ORDER BY total_revenue DESC
LIMIT 30

UNION ALL

-- Check campaign extraction from AnyTrack
SELECT 
  'AnyTrack Campaign Extraction' AS analysis_type,
  COALESCE(mainattribution.campaign, customparams.utm_campaign, '(no campaign)') AS campaign_raw,
  `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, mainattribution.campaign, customparams.utm_campaign) AS extracted_campaign,
  COUNT(*) AS record_count,
  SUM(SAFE_CAST(eventvalue AS FLOAT64)) AS total_revenue,
  0 AS unique_slugs
FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase`
WHERE DATE(TIMESTAMP(eventtime), 'America/New_York') >= '2025-08-01'
  AND mainattribution.source LIKE '%arei_yv_%'  -- Focus on FB revenue
GROUP BY 1,2,3
ORDER BY total_revenue DESC
LIMIT 20;
