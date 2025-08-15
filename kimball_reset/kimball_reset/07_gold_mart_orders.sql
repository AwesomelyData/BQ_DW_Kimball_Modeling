-- =====================================================
-- GOLD MART: Orders by Landing Page and Day
-- Ready for Looker/BI consumption
-- =====================================================

CREATE OR REPLACE VIEW `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_orders` AS
SELECT
  -- Date attributes
  f.date_key,
  dd.year,
  dd.month,
  dd.yyyymm,
  dd.quarter,
  dd.day_name,
  dd.weekend_flag,
  
  -- Landing page attributes
  dl.lp_path_canon AS landing_page_canonical,
  dl.lp_path_norm AS landing_page_normalized,
  dl.lp_category,
  dl.path_variants,
  
  -- Source attributes  
  ds.source_norm,
  ds.source_category,
  ds.platform_group,
  ds.source_variants,
  
  -- Campaign attributes
  dc.campaign_name,
  dc.creative_type,
  dc.targeting_type,
  dc.age_range,
  dc.source_types,
  
  -- Revenue metrics
  f.revenue_usd,
  f.units AS total_units,
  f.core_units,
  f.twopay_units,
  f.bump_units,
  f.oto_units,
  
  -- Calculated metrics
  SAFE_DIVIDE(f.revenue_usd, f.units) AS revenue_per_unit,
  SAFE_DIVIDE(f.bump_units, f.core_units) AS bump_rate,
  SAFE_DIVIDE(f.oto_units, f.core_units) AS oto_rate,
  SAFE_DIVIDE(f.bump_units + f.oto_units, f.core_units) AS upsell_rate

FROM `arei-facebook-data.AWSLY_SILVER_DATA.fact_orders_daily` f
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_date` dd 
  ON f.date_key = dd.date_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_landing_page` dl 
  ON f.lp_key = dl.lp_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_source` ds 
  ON f.source_key = ds.source_key
LEFT JOIN `arei-facebook-data.AWSLY_SILVER_DATA.dim_campaign` dc 
  ON f.campaign_key = dc.campaign_key;
