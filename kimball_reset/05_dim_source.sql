-- =====================================================
-- DIMENSION TABLE: Source
-- Built from the fact tables to ensure consistency  
-- =====================================================

CREATE OR REPLACE TABLE `arei-facebook-data.AWSLY_SILVER_DATA.dim_source` AS

WITH 
-- Get all unique source keys from both fact tables
all_source_keys AS (
  SELECT DISTINCT source_key 
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
  WHERE source_key IS NOT NULL
  
  UNION DISTINCT
  
  SELECT DISTINCT source_key 
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`
  WHERE source_key IS NOT NULL
),

-- Get representative examples of actual source values for each source_key
source_examples AS (
  SELECT 
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(mainattribution.source) AS source_key,
    ANY_VALUE(`arei-facebook-data.AWSLY_SILVER_DATA._clean`(mainattribution.source)) AS source_norm,
    COUNT(DISTINCT mainattribution.source) AS source_variants
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase`
  WHERE mainattribution.source IS NOT NULL
  GROUP BY 1
  
  UNION ALL
  
  SELECT 
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(mainattribution.source) AS source_key,
    ANY_VALUE(`arei-facebook-data.AWSLY_SILVER_DATA._clean`(mainattribution.source)) AS source_norm,
    COUNT(DISTINCT mainattribution.source) AS source_variants
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_advpageview`
  WHERE mainattribution.source IS NOT NULL
  GROUP BY 1
),

-- Consolidate examples by source_key
consolidated_examples AS (
  SELECT 
    source_key,
    ANY_VALUE(source_norm) AS source_norm,
    SUM(source_variants) AS total_variants
  FROM source_examples
  GROUP BY source_key
)

SELECT
  k.source_key,
  COALESCE(e.source_norm, '(unknown)') AS source_norm,
  COALESCE(e.total_variants, 0) AS source_variants,
  -- Categorize sources
  CASE 
    WHEN COALESCE(e.source_norm, '') LIKE '%facebook%' OR COALESCE(e.source_norm, '') LIKE '%fb%' THEN 'Facebook'
    WHEN COALESCE(e.source_norm, '') LIKE '%google%' OR COALESCE(e.source_norm, '') LIKE '%goog%' THEN 'Google'
    WHEN COALESCE(e.source_norm, '') LIKE '%tiktok%' OR COALESCE(e.source_norm, '') LIKE '%tt%' THEN 'TikTok'
    WHEN COALESCE(e.source_norm, '') LIKE '%youtube%' OR COALESCE(e.source_norm, '') LIKE '%yt%' THEN 'YouTube'
    WHEN COALESCE(e.source_norm, '') LIKE '%instagram%' OR COALESCE(e.source_norm, '') LIKE '%ig%' THEN 'Instagram'
    WHEN COALESCE(e.source_norm, '') LIKE '%email%' OR COALESCE(e.source_norm, '') LIKE '%mail%' THEN 'Email'
    WHEN COALESCE(e.source_norm, '') LIKE '%organic%' OR COALESCE(e.source_norm, '') LIKE '%direct%' THEN 'Organic'
    WHEN COALESCE(e.source_norm, '') = '' OR e.source_norm IS NULL THEN 'Unknown'
    ELSE 'Other Paid'
  END AS source_category,
  -- Platform grouping for easier analysis
  CASE 
    WHEN COALESCE(e.source_norm, '') LIKE '%facebook%' OR COALESCE(e.source_norm, '') LIKE '%fb%' 
      OR COALESCE(e.source_norm, '') LIKE '%instagram%' OR COALESCE(e.source_norm, '') LIKE '%ig%' THEN 'Meta'
    WHEN COALESCE(e.source_norm, '') LIKE '%google%' OR COALESCE(e.source_norm, '') LIKE '%goog%'
      OR COALESCE(e.source_norm, '') LIKE '%youtube%' OR COALESCE(e.source_norm, '') LIKE '%yt%' THEN 'Google'
    WHEN COALESCE(e.source_norm, '') LIKE '%tiktok%' OR COALESCE(e.source_norm, '') LIKE '%tt%' THEN 'ByteDance'
    WHEN COALESCE(e.source_norm, '') LIKE '%email%' OR COALESCE(e.source_norm, '') LIKE '%mail%' 
      OR COALESCE(e.source_norm, '') LIKE '%organic%' OR COALESCE(e.source_norm, '') LIKE '%direct%' THEN 'Owned'
    WHEN COALESCE(e.source_norm, '') = '' OR e.source_norm IS NULL THEN 'Unknown'
    ELSE 'Other'
  END AS platform_group
FROM all_source_keys k
LEFT JOIN consolidated_examples e USING (source_key)
ORDER BY k.source_key;
