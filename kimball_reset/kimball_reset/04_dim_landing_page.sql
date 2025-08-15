-- =====================================================
-- DIMENSION TABLE: Landing Page
-- Built from the fact tables to ensure consistency
-- =====================================================

CREATE OR REPLACE TABLE `arei-facebook-data.AWSLY_SILVER_DATA.dim_landing_page` AS

WITH 
-- Get all unique landing page keys from both fact tables
all_lp_keys AS (
  SELECT DISTINCT lp_key 
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
  WHERE lp_key IS NOT NULL
  
  UNION DISTINCT
  
  SELECT DISTINCT lp_key 
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`
  WHERE lp_key IS NOT NULL
),

-- Get representative examples of actual paths for each lp_key
path_examples AS (
  SELECT 
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(landing_page_path) AS lp_key,
    ANY_VALUE(`arei-facebook-data.AWSLY_SILVER_DATA._lp_norm`(landing_page_path)) AS lp_path_norm,
    ANY_VALUE(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(landing_page_path)) AS lp_path_canon,
    COUNT(DISTINCT landing_page_path) AS path_variants
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase`
  WHERE landing_page_path IS NOT NULL
  GROUP BY 1
  
  UNION ALL
  
  SELECT 
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(landing_page_path) AS lp_key,
    ANY_VALUE(`arei-facebook-data.AWSLY_SILVER_DATA._lp_norm`(landing_page_path)) AS lp_path_norm,
    ANY_VALUE(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(landing_page_path)) AS lp_path_canon,
    COUNT(DISTINCT landing_page_path) AS path_variants
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_advpageview`
  WHERE landing_page_path IS NOT NULL
  GROUP BY 1
),

-- Consolidate examples by lp_key
consolidated_examples AS (
  SELECT 
    lp_key,
    ANY_VALUE(lp_path_norm) AS lp_path_norm,
    ANY_VALUE(lp_path_canon) AS lp_path_canon,
    SUM(path_variants) AS total_variants
  FROM path_examples
  GROUP BY lp_key
)

SELECT
  k.lp_key,
  COALESCE(e.lp_path_norm, '(unknown)') AS lp_path_norm,
  COALESCE(e.lp_path_canon, '(unknown)') AS lp_path_canon,
  COALESCE(e.total_variants, 0) AS path_variants,
  -- Categorize landing pages
  CASE 
    WHEN COALESCE(e.lp_path_canon, '') LIKE '%vsl%' THEN 'VSL'
    WHEN COALESCE(e.lp_path_canon, '') LIKE '%adv%' THEN 'Advertorial'
    WHEN COALESCE(e.lp_path_canon, '') LIKE '%quiz%' THEN 'Quiz'
    WHEN COALESCE(e.lp_path_canon, '') LIKE '%order%' THEN 'Order Page'
    WHEN COALESCE(e.lp_path_canon, '') = '' OR e.lp_path_canon IS NULL THEN 'Unknown'
    ELSE 'Other'
  END AS lp_category
FROM all_lp_keys k
LEFT JOIN consolidated_examples e USING (lp_key)
ORDER BY k.lp_key;
