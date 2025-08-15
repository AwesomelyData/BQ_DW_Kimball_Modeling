-- =====================================================
-- FACT TABLE: Orders Daily (FB-ONLY REVENUE)
-- Aggregate-first approach to avoid schema drift
-- =====================================================
-- Grain: one row per (date_key, lp_key, source_key, campaign_key)
-- STRICT FB FILTER: Only includes revenue from Facebook-attributed traffic
-- Uses same filter logic as anytrack_landing_page_by_day_v10

CREATE OR REPLACE TABLE `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
PARTITION BY date_key
CLUSTER BY lp_key, source_key, campaign_key AS

WITH

-- ----- Core purchases -----
core AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(p.mainattribution.source, p.landing_page_path)
    ) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.customparams.utm_campaign)
    ) AS campaign_key,
    SUM(SAFE_CAST(p.eventvalue AS FLOAT64)) AS revenue_usd,
    COUNT(*) AS units,
    COUNT(*) AS core_units,
    0 AS twopay_units,
    0 AS bump_units,
    0 AS oto_units
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_purchase` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4
),

-- ----- Two-pay purchases -----
twopay AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(p.mainattribution.source, p.landing_page_path)
    ) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.customparams.utm_campaign)
    ) AS campaign_key,
    SUM(SAFE_CAST(p.eventvalue AS FLOAT64)) AS revenue_usd,
    COUNT(*) AS units,
    0 AS core_units,
    COUNT(*) AS twopay_units,
    0 AS bump_units,
    0 AS oto_units
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_twopaypurchase` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4
),

-- ----- Bump purchases -----
bump AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(p.mainattribution.source, p.landing_page_path)
    ) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.customparams.utm_campaign)
    ) AS campaign_key,
    SUM(SAFE_CAST(p.eventvalue AS FLOAT64)) AS revenue_usd,
    COUNT(*) AS units,
    0 AS core_units,
    0 AS twopay_units,
    COUNT(*) AS bump_units,
    0 AS oto_units
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_bump` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4
),

-- ----- OTO1 purchases -----
oto1 AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(p.mainattribution.source, p.landing_page_path)
    ) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.customparams.utm_campaign)
    ) AS campaign_key,
    SUM(SAFE_CAST(p.eventvalue AS FLOAT64)) AS revenue_usd,
    COUNT(*) AS units,
    0 AS core_units,
    0 AS twopay_units,
    0 AS bump_units,
    COUNT(*) AS oto_units
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_oto1purchase` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4
),

-- ----- OTO2 purchases -----
oto2 AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(p.mainattribution.source, p.landing_page_path)
    ) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.customparams.utm_campaign)
    ) AS campaign_key,
    SUM(SAFE_CAST(p.eventvalue AS FLOAT64)) AS revenue_usd,
    COUNT(*) AS units,
    0 AS core_units,
    0 AS twopay_units,
    0 AS bump_units,
    COUNT(*) AS oto_units
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_oto2purchase` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4
),

-- ----- OTO3 purchases -----
oto3 AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(p.mainattribution.source, p.landing_page_path)
    ) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.customparams.utm_campaign)
    ) AS campaign_key,
    SUM(SAFE_CAST(p.eventvalue AS FLOAT64)) AS revenue_usd,
    COUNT(*) AS units,
    0 AS core_units,
    0 AS twopay_units,
    0 AS bump_units,
    COUNT(*) AS oto_units
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_oto3purchase` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4
),

-- ----- OTO4 purchases -----
oto4 AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(p.mainattribution.source, p.landing_page_path)
    ) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.customparams.utm_campaign)
    ) AS campaign_key,
    SUM(SAFE_CAST(p.eventvalue AS FLOAT64)) AS revenue_usd,
    COUNT(*) AS units,
    0 AS core_units,
    0 AS twopay_units,
    0 AS bump_units,
    COUNT(*) AS oto_units
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_oto4purchase` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4
),

-- ----- OTO5 purchases -----
oto5 AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.sl) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(p.mainattribution.source, p.sl)
    ) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.customparams.utm_campaign)
    ) AS campaign_key,
    SUM(SAFE_CAST(p.eventvalue AS FLOAT64)) AS revenue_usd,
    COUNT(*) AS units,
    0 AS core_units,
    0 AS twopay_units,
    0 AS bump_units,
    COUNT(*) AS oto_units
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_oto5purchase` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4
),

-- ----- Union all the tiny, aligned aggregates -----
all_daily AS (
  SELECT * FROM core
  UNION ALL SELECT * FROM twopay
  UNION ALL SELECT * FROM bump
  UNION ALL SELECT * FROM oto1
  UNION ALL SELECT * FROM oto2
  UNION ALL SELECT * FROM oto3
  UNION ALL SELECT * FROM oto4
  UNION ALL SELECT * FROM oto5
)

-- Final aggregation to consolidate by grain with Unknown protection
SELECT
  date_key,
  COALESCE(lp_key, 0) AS lp_key,
  COALESCE(source_key, 0) AS source_key,
  COALESCE(campaign_key, 0) AS campaign_key,
  SUM(revenue_usd) AS revenue_usd,
  SUM(units) AS units,
  SUM(core_units) AS core_units,
  SUM(twopay_units) AS twopay_units,
  SUM(bump_units) AS bump_units,
  SUM(oto_units) AS oto_units
FROM all_daily
GROUP BY 1,2,3,4;
