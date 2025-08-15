-- =====================================================
-- FACT TABLE: Pageviews Daily (FB-ONLY TRAFFIC)
-- Aggregate-first approach for pageview events
-- =====================================================
-- Grain: one row per (date_key, lp_key, source_key, campaign_key, view_type)
-- STRICT FB FILTER: Only includes pageviews from Facebook-attributed traffic
-- Uses same filter logic as anytrack_landing_page_by_day_v10

CREATE OR REPLACE TABLE `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`
PARTITION BY date_key
CLUSTER BY lp_key, source_key, campaign_key AS

WITH

-- ----- Advertisement pageviews -----
adv AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(p.mainattribution.source) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.mainattribution.content) --attributions.campaign for id, 
    ) AS campaign_key,
    'adv' AS view_type,
    COUNT(*) AS views
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_advpageview` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4,5
),

-- ----- VSL pageviews -----
vsl AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(p.mainattribution.source) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.mainattribution.campaign)
    ) AS campaign_key,
    'vsl' AS view_type,
    COUNT(*) AS views
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_vslpageview` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4,5
),

-- ----- Landing pageviews -----
landing AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(p.mainattribution.source) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.mainattribution.campaign)
    ) AS campaign_key,
    'landing' AS view_type,
    COUNT(*) AS views
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_landingpageview` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4,5
),

-- ----- Flow pageviews -----
flow AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(p.mainattribution.source) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.mainattribution.campaign)
    ) AS campaign_key,
    'flow' AS view_type,
    COUNT(*) AS views
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_flowpageview` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4,5
),

-- ----- Order pageviews -----
order_page AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(p.mainattribution.source) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.mainattribution.campaign)
    ) AS campaign_key,
    'order' AS view_type,
    COUNT(*) AS views
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_orderpageview` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4,5
),

-- ----- Order step 1 pageviews -----
order_step1 AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(p.mainattribution.source) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.mainattribution.campaign)
    ) AS campaign_key,
    'order_step1' AS view_type,
    COUNT(*) AS views
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_orderstep1pageview` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4,5
),

-- ----- Order step 2 pageviews -----
order_step2 AS (
  SELECT
    DATE(TIMESTAMP(p.eventtime), 'America/New_York') AS date_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p.landing_page_path) AS lp_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(p.mainattribution.source) AS source_key,
    `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(
      `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(NULL, p.mainattribution.campaign, p.mainattribution.campaign)
    ) AS campaign_key,
    'order_step2' AS view_type,
    COUNT(*) AS views
  FROM `arei-facebook-data.hevo_dataset_arei_facebook_data_yCCs.anytrack_orderstep2pageview` p
  WHERE DATE(TIMESTAMP(p.eventtime), 'America/New_York') >= '2023-01-01'
    AND (p.mainattribution.source = 'facebook' 
         OR p.mainattribution.source = 'fb' 
         OR p.mainattribution.source = 'ig' 
         OR p.mainattribution.source LIKE '%arei_yv_%_fb'  -- Include all our canonical FB sources
         OR p.location LIKE '%&fbclid%'
         OR p.location LIKE '%utm_source=fb%'
         OR p.location LIKE '%utm_source=facebook%')
  GROUP BY 1,2,3,4,5
),

-- ----- Union all pageview types -----
all_views AS (
  SELECT * FROM adv
  UNION ALL SELECT * FROM vsl
  UNION ALL SELECT * FROM landing
  UNION ALL SELECT * FROM flow
  UNION ALL SELECT * FROM order_page
  UNION ALL SELECT * FROM order_step1
  UNION ALL SELECT * FROM order_step2
)

SELECT * FROM all_views;
