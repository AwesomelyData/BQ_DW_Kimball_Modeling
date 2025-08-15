-- =====================================================
-- FACT TABLE: FB Spend Daily
-- Using ENHANCED FB dataset with dual URL enrichment
-- =====================================================
-- Grain: one row per (date_key, lp_key, source_key, campaign_key)
-- Uses v5_2 table with links_from_fb_reports_v2 enrichment for better coverage

CREATE OR REPLACE TABLE `arei-facebook-data.AWSLY_SILVER_DATA.fact_fb_spend_daily`
PARTITION BY date_key
CLUSTER BY lp_key, source_key, campaign_key AS

SELECT
  date AS date_key,
  -- Use ENHANCED destination slug for better LP coverage
  COALESCE(`arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(enhanced_destination_slug), 0) AS lp_key,
  COALESCE(`arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(campaign_id), 0) AS campaign_key,
  -- Map source using account ID for precise alignment
  COALESCE(`arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
    `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(ads_account_id, enhanced_destination_slug)
  ), 0) AS source_key,
  
  -- Core metrics (aggregated to handle any potential duplicates)
  SUM(SAFE_CAST(spend AS FLOAT64)) AS spend_usd,
  SUM(SAFE_CAST(impressions AS FLOAT64)) AS impressions,
  SUM(SAFE_CAST(clicks AS FLOAT64)) AS clicks,
  SUM(SAFE_CAST(inline_link_clicks AS FLOAT64)) AS link_clicks,
  
  -- Calculated metrics (weighted averages where appropriate)
  SAFE_DIVIDE(SUM(SAFE_CAST(clicks AS FLOAT64)), SUM(SAFE_CAST(impressions AS FLOAT64))) AS ctr,
  SAFE_DIVIDE(SUM(SAFE_CAST(inline_link_clicks AS FLOAT64)), SUM(SAFE_CAST(clicks AS FLOAT64))) AS link_click_rate,
  SAFE_DIVIDE(SUM(SAFE_CAST(spend AS FLOAT64)), SUM(SAFE_CAST(clicks AS FLOAT64))) AS cpc,
  SAFE_DIVIDE(SUM(SAFE_CAST(spend AS FLOAT64)), SUM(SAFE_CAST(impressions AS FLOAT64)) / 1000) AS cpm,
  
  -- Additional metrics for analysis
  AVG(SAFE_CAST(frequency AS FLOAT64)) AS avg_frequency,
  
  -- Metadata for debugging
  COUNT(*) AS record_count,
  COUNT(DISTINCT ad_id) AS unique_ads,
  COUNT(DISTINCT campaign_id) AS unique_campaigns,
  
  -- Campaign metadata for debugging
  ANY_VALUE(campaign_name) AS campaign_name,
  ANY_VALUE(enr_campaign_name) AS enr_campaign_name

FROM `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5_2`
WHERE date IS NOT NULL 
  AND date >= '2023-01-01'
  AND SAFE_CAST(spend AS FLOAT64) > 0  -- Only include records with actual spend
  -- REMOVED: enhanced_destination_slug filter to capture ALL FB spend
  -- REMOVED: extraction_status filter to avoid excluding valid spend
GROUP BY 1,2,3,4;
