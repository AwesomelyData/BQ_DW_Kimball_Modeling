-- =====================================================
-- GOLD MART: FB Unified Spend & Revenue (Zero-Filled)
-- Strict alignment with no fanout, ready for BI tools
-- =====================================================
-- Combines spend, revenue, and pageviews with consistent grain
-- All missing metrics filled with 0 (no NULLs for Looker)

CREATE OR REPLACE VIEW `arei-facebook-data.AWSLY_GOLD_DATA.mart_fb_lp_day_unified` AS

WITH 
-- Spend aggregated to daily grain
spend_agg AS (
  SELECT 
    date_key, 
    lp_key, 
    source_key, 
    campaign_key,
    SUM(spend_usd) AS spend_usd, 
    SUM(impressions) AS impressions,
    SUM(clicks) AS clicks,
    SUM(link_clicks) AS link_clicks,
    AVG(ctr) AS avg_ctr,
    AVG(cpc) AS avg_cpc,
    AVG(cpm) AS avg_cpm
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_fb_spend_daily`
  GROUP BY 1,2,3,4
),

-- Revenue aggregated to daily grain  
revenue_agg AS (
  SELECT 
    date_key, 
    lp_key, 
    source_key, 
    campaign_key,
    SUM(revenue_usd) AS revenue_usd, 
    SUM(units) AS orders,
    SUM(core_units) AS core_orders,
    SUM(twopay_units) AS twopay_orders,
    SUM(bump_units) AS bump_orders,
    SUM(oto_units) AS oto_orders
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily`
  GROUP BY 1,2,3,4
),

-- Pageviews aggregated to daily grain (pivot view types)
pageviews_agg AS (
  SELECT
    date_key,
    lp_key, 
    source_key,
    campaign_key,
    SUM(CASE WHEN view_type = 'adv' THEN views ELSE 0 END) AS adv_views,
    SUM(CASE WHEN view_type = 'vsl' THEN views ELSE 0 END) AS vsl_views,
    SUM(CASE WHEN view_type = 'landing' THEN views ELSE 0 END) AS landing_views,
    SUM(CASE WHEN view_type = 'flow' THEN views ELSE 0 END) AS flow_views,
    SUM(CASE WHEN view_type = 'order' THEN views ELSE 0 END) AS order_views,
    SUM(CASE WHEN view_type = 'order_step1' THEN views ELSE 0 END) AS order_step1_views,
    SUM(CASE WHEN view_type = 'order_step2' THEN views ELSE 0 END) AS order_step2_views,
    SUM(views) AS total_views
  FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_pageviews_daily`
  GROUP BY 1,2,3,4
)

SELECT
  -- Grain: use COALESCE to handle FULL JOIN NULLs
  COALESCE(s.date_key, r.date_key, v.date_key) AS date_key,
  COALESCE(s.lp_key, r.lp_key, v.lp_key) AS lp_key,
  COALESCE(s.source_key, r.source_key, v.source_key) AS source_key,
  COALESCE(s.campaign_key, r.campaign_key, v.campaign_key) AS campaign_key,
  
  -- Date attributes
  dd.year,
  dd.month,
  dd.yyyymm,
  dd.quarter,
  dd.day_name,
  dd.weekend_flag,
  
  -- Landing page attributes
  COALESCE(dl.lp_path_canon, '(unknown)') AS landing_page_canonical,
  COALESCE(dl.lp_path_norm, '(unknown)') AS landing_page_normalized,
  COALESCE(dl.lp_category, 'Unknown') AS lp_category,
  
  -- Source attributes  
  COALESCE(ds.source_norm, '(unknown)') AS source_norm,
  COALESCE(ds.source_category, 'Unknown') AS source_category,
  COALESCE(ds.platform_group, 'Unknown') AS platform_group,
  
  -- Campaign attributes
  COALESCE(dc.campaign_name, '(unknown)') AS campaign_name,
  COALESCE(dc.creative_type, 'Unknown') AS creative_type,
  COALESCE(dc.targeting_type, 'Unknown') AS targeting_type,
  COALESCE(dc.age_range, 'Unknown') AS age_range,
  COALESCE(dc.source_types, 'Unknown') AS source_types,
  
  -- Spend metrics (zero-filled)
  COALESCE(s.spend_usd, 0) AS spend_usd,
  COALESCE(s.impressions, 0) AS impressions,
  COALESCE(s.clicks, 0) AS clicks,
  COALESCE(s.link_clicks, 0) AS link_clicks,
  COALESCE(s.avg_ctr, 0) AS avg_ctr,
  COALESCE(s.avg_cpc, 0) AS avg_cpc,
  COALESCE(s.avg_cpm, 0) AS avg_cpm,
  
  -- Revenue metrics (zero-filled)
  COALESCE(r.revenue_usd, 0) AS revenue_usd,
  COALESCE(r.orders, 0) AS orders,
  COALESCE(r.core_orders, 0) AS core_orders,
  COALESCE(r.twopay_orders, 0) AS twopay_orders,
  COALESCE(r.bump_orders, 0) AS bump_orders,
  COALESCE(r.oto_orders, 0) AS oto_orders,
  
  -- Pageview metrics (zero-filled)
  COALESCE(v.adv_views, 0) AS adv_views,
  COALESCE(v.vsl_views, 0) AS vsl_views,
  COALESCE(v.landing_views, 0) AS landing_views,
  COALESCE(v.flow_views, 0) AS flow_views,
  COALESCE(v.order_views, 0) AS order_views,
  COALESCE(v.order_step1_views, 0) AS order_step1_views,
  COALESCE(v.order_step2_views, 0) AS order_step2_views,
  COALESCE(v.total_views, 0) AS total_views,
  
  -- Calculated KPIs (safe division, zero-filled)
  SAFE_DIVIDE(COALESCE(r.revenue_usd, 0), NULLIF(COALESCE(s.spend_usd, 0), 0)) AS roas,
  SAFE_DIVIDE(COALESCE(r.revenue_usd, 0), NULLIF(COALESCE(r.orders, 0), 0)) AS aov,
  SAFE_DIVIDE(COALESCE(r.orders, 0), NULLIF(COALESCE(v.total_views, 0), 0)) AS conversion_rate,
  SAFE_DIVIDE(COALESCE(r.orders, 0), NULLIF(COALESCE(v.adv_views, 0), 0)) AS adv_conversion_rate,
  SAFE_DIVIDE(COALESCE(r.orders, 0), NULLIF(COALESCE(v.vsl_views, 0), 0)) AS vsl_conversion_rate,
  SAFE_DIVIDE(COALESCE(s.spend_usd, 0), NULLIF(COALESCE(r.orders, 0), 0)) AS cpa,
  SAFE_DIVIDE(COALESCE(v.vsl_views, 0), NULLIF(COALESCE(v.adv_views, 0), 0)) AS adv_to_vsl_rate,
  SAFE_DIVIDE(COALESCE(v.order_views, 0), NULLIF(COALESCE(v.vsl_views, 0), 0)) AS vsl_to_order_rate,
  SAFE_DIVIDE(COALESCE(r.orders, 0), NULLIF(COALESCE(v.order_views, 0), 0)) AS order_completion_rate,
  SAFE_DIVIDE(COALESCE(r.bump_orders + r.oto_orders, 0), NULLIF(COALESCE(r.core_orders, 0), 0)) AS upsell_rate,
  SAFE_DIVIDE(COALESCE(r.revenue_usd, 0), NULLIF(COALESCE(v.total_views, 0), 0)) AS revenue_per_view

FROM spend_agg s
FULL JOIN revenue_agg r USING (date_key, lp_key, source_key, campaign_key)
FULL JOIN pageviews_agg v USING (date_key, lp_key, source_key, campaign_key)
-- Join dimensions (LEFT JOIN so we keep all grain combinations)
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_date` dd 
  ON COALESCE(s.date_key, r.date_key, v.date_key) = dd.date_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_landing_page` dl 
  ON COALESCE(s.lp_key, r.lp_key, v.lp_key) = dl.lp_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_source` ds 
  ON COALESCE(s.source_key, r.source_key, v.source_key) = ds.source_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_campaign` dc 
  ON COALESCE(s.campaign_key, r.campaign_key, v.campaign_key) = dc.campaign_key;
