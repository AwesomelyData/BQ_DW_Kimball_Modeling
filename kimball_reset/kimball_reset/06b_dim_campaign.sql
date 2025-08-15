-- =====================================================
-- DIMENSION TABLE: Campaign
-- Built from the fact tables to ensure consistency
-- =====================================================

CREATE OR REPLACE TABLE `arei-facebook-data.AWSLY_SILVER_DATA.dim_campaign` AS

WITH 
-- Get all unique campaign keys from both fact tables
all_campaign_keys AS (
  SELECT DISTINCT campaign_key 
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_fb_spend_daily`
  WHERE campaign_key IS NOT NULL
  
  UNION DISTINCT
  
  SELECT DISTINCT campaign_key 
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
  WHERE campaign_key IS NOT NULL
),

-- Get examples from FB spend data
fb_campaign_examples AS (
  SELECT 
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(campaign_id) AS campaign_key,
    ANY_VALUE(campaign_name) AS campaign_name,
    ANY_VALUE(enr_campaign_name) AS enr_campaign_name,
    ANY_VALUE(campaign_id) AS sample_campaign_id,
    COUNT(DISTINCT ad_id) AS unique_ads,
    COUNT(*) AS total_records,
    'FB' AS source_type
  FROM `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5`
  WHERE campaign_id IS NOT NULL
  GROUP BY 1
),

-- Get examples from AnyTrack revenue data
anytrack_campaign_examples AS (
  SELECT 
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, mainattribution.campaign, customparams.utm_campaign)
    ) AS campaign_key,
    ANY_VALUE(customparams.utm_campaign) AS campaign_name,
    ANY_VALUE(mainattribution.campaign) AS enr_campaign_name,
    ANY_VALUE(COALESCE(mainattribution.campaign, customparams.utm_campaign)) AS sample_campaign_id,
    0 AS unique_ads,
    COUNT(*) AS total_records,
    'AnyTrack' AS source_type
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase`
  WHERE (mainattribution.campaign IS NOT NULL OR customparams.utm_campaign IS NOT NULL)
  GROUP BY 1
),

-- Combine all campaign examples
campaign_examples AS (
  SELECT * FROM fb_campaign_examples
  UNION ALL
  SELECT * FROM anytrack_campaign_examples
),

-- Consolidate examples by campaign_key
consolidated_examples AS (
  SELECT 
    campaign_key,
    ANY_VALUE(campaign_name) AS campaign_name,
    ANY_VALUE(enr_campaign_name) AS enr_campaign_name,
    ANY_VALUE(sample_campaign_id) AS sample_campaign_id,
    SUM(unique_ads) AS total_unique_ads,
    SUM(total_records) AS total_records,
    STRING_AGG(DISTINCT source_type, ', ') AS source_types
  FROM campaign_examples
  GROUP BY campaign_key
)

SELECT
  k.campaign_key,
  COALESCE(e.campaign_name, '(unknown)') AS campaign_name,
  COALESCE(e.enr_campaign_name, '(unknown)') AS enr_campaign_name,
  COALESCE(e.sample_campaign_id, '(unknown)') AS sample_campaign_id,
  COALESCE(e.total_unique_ads, 0) AS total_unique_ads,
  COALESCE(e.total_records, 0) AS total_records,
  COALESCE(e.source_types, 'Unknown') AS source_types,
  
  -- Extract campaign metadata from name
  CASE 
    WHEN COALESCE(e.campaign_name, '') LIKE '%video%' THEN 'Video'
    WHEN COALESCE(e.campaign_name, '') LIKE '%image%' THEN 'Image'
    WHEN COALESCE(e.campaign_name, '') LIKE '%carousel%' THEN 'Carousel'
    WHEN COALESCE(e.campaign_name, '') = '' OR e.campaign_name IS NULL THEN 'Unknown'
    ELSE 'Other'
  END AS creative_type,
  
  -- Extract targeting info
  CASE 
    WHEN COALESCE(e.campaign_name, '') LIKE '%broad%' THEN 'Broad'
    WHEN COALESCE(e.campaign_name, '') LIKE '%interest%' THEN 'Interest'
    WHEN COALESCE(e.campaign_name, '') LIKE '%lookalike%' THEN 'Lookalike'
    WHEN COALESCE(e.campaign_name, '') = '' OR e.campaign_name IS NULL THEN 'Unknown'
    ELSE 'Other'
  END AS targeting_type,
  
  -- Extract age range
  CASE 
    WHEN COALESCE(e.campaign_name, '') LIKE '%18-65%' THEN '18-65'
    WHEN COALESCE(e.campaign_name, '') LIKE '%18-35%' THEN '18-35'
    WHEN COALESCE(e.campaign_name, '') LIKE '%35-65%' THEN '35-65'
    WHEN COALESCE(e.campaign_name, '') = '' OR e.campaign_name IS NULL THEN 'Unknown'
    ELSE 'Other'
  END AS age_range
  
FROM all_campaign_keys k
LEFT JOIN consolidated_examples e USING (campaign_key)
ORDER BY k.campaign_key;
