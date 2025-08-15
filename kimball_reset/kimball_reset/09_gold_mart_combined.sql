-- =====================================================
-- GOLD MART: Combined Orders and Pageviews  
-- Unified view for conversion analysis
-- =====================================================

CREATE OR REPLACE VIEW `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_combined` AS

WITH 
-- Aggregate pageviews by grain (without view_type)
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
  -- Date attributes
  COALESCE(o.date_key, p.date_key) AS date_key,
  dd.year,
  dd.month,
  dd.yyyymm,
  dd.quarter,
  dd.day_name,
  dd.weekend_flag,
  
  -- Landing page attributes  
  COALESCE(o.lp_key, p.lp_key) AS lp_key,
  dl.lp_path_canon AS landing_page_canonical,
  dl.lp_path_norm AS landing_page_normalized,
  dl.lp_category,
  
  -- Source attributes
  COALESCE(o.source_key, p.source_key) AS source_key,
  ds.source_norm,
  ds.source_category,
  ds.platform_group,
  
  -- Campaign attributes
  COALESCE(o.campaign_key, p.campaign_key) AS campaign_key,
  dc.campaign_name,
  dc.creative_type,
  dc.targeting_type,
  dc.age_range,
  
  -- Revenue metrics (from orders)
  COALESCE(o.revenue_usd, 0) AS revenue_usd,
  COALESCE(o.units, 0) AS total_units,
  COALESCE(o.core_units, 0) AS core_units,
  COALESCE(o.twopay_units, 0) AS twopay_units,
  COALESCE(o.bump_units, 0) AS bump_units,
  COALESCE(o.oto_units, 0) AS oto_units,
  
  -- Pageview metrics
  COALESCE(p.adv_views, 0) AS adv_views,
  COALESCE(p.vsl_views, 0) AS vsl_views,
  COALESCE(p.landing_views, 0) AS landing_views,
  COALESCE(p.flow_views, 0) AS flow_views,
  COALESCE(p.order_views, 0) AS order_views,
  COALESCE(p.order_step1_views, 0) AS order_step1_views,
  COALESCE(p.order_step2_views, 0) AS order_step2_views,
  COALESCE(p.total_views, 0) AS total_views,
  
  -- Conversion metrics
  SAFE_DIVIDE(COALESCE(o.units, 0), COALESCE(p.adv_views, 0)) AS adv_conversion_rate,
  SAFE_DIVIDE(COALESCE(o.units, 0), COALESCE(p.vsl_views, 0)) AS vsl_conversion_rate,
  SAFE_DIVIDE(COALESCE(o.units, 0), COALESCE(p.landing_views, 0)) AS landing_conversion_rate,
  SAFE_DIVIDE(COALESCE(o.units, 0), COALESCE(p.total_views, 0)) AS overall_conversion_rate,
  
  -- Funnel metrics
  SAFE_DIVIDE(COALESCE(p.vsl_views, 0), COALESCE(p.adv_views, 0)) AS adv_to_vsl_rate,
  SAFE_DIVIDE(COALESCE(p.order_views, 0), COALESCE(p.vsl_views, 0)) AS vsl_to_order_rate,
  SAFE_DIVIDE(COALESCE(o.units, 0), COALESCE(p.order_views, 0)) AS order_completion_rate,
  
  -- Revenue per view
  SAFE_DIVIDE(COALESCE(o.revenue_usd, 0), COALESCE(p.total_views, 0)) AS revenue_per_view,
  SAFE_DIVIDE(COALESCE(o.revenue_usd, 0), COALESCE(p.adv_views, 0)) AS revenue_per_adv_view,
  SAFE_DIVIDE(COALESCE(o.revenue_usd, 0), COALESCE(p.vsl_views, 0)) AS revenue_per_vsl_view

FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily` o
FULL OUTER JOIN pageviews_agg p 
  ON o.date_key = p.date_key 
  AND o.lp_key = p.lp_key
  AND o.source_key = p.source_key  
  AND o.campaign_key = p.campaign_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_date` dd 
  ON COALESCE(o.date_key, p.date_key) = dd.date_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_landing_page` dl 
  ON COALESCE(o.lp_key, p.lp_key) = dl.lp_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_source` ds 
  ON COALESCE(o.source_key, p.source_key) = ds.source_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_campaign` dc 
  ON COALESCE(o.campaign_key, p.campaign_key) = dc.campaign_key;
