-- =====================================================
-- EXAMPLE QUERIES
-- Common business questions answered with the new schema
-- =====================================================

-- ============= REVENUE ANALYSIS =============

-- Daily revenue by landing page (last 30 days)
SELECT 
  date_key,
  landing_page_canonical,
  platform_group,
  SUM(revenue_usd) AS revenue,
  SUM(total_units) AS orders,
  ROUND(AVG(revenue_per_unit), 2) AS avg_order_value
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_orders`
WHERE date_key >= CURRENT_DATE() - 30
GROUP BY 1,2,3
ORDER BY date_key DESC, revenue DESC;

-- Top performing landing pages by revenue (last 7 days)  
SELECT
  landing_page_canonical,
  lp_category,
  SUM(revenue_usd) AS total_revenue,
  SUM(total_units) AS total_orders,
  ROUND(SUM(revenue_usd) / SUM(total_units), 2) AS aov,
  ROUND(AVG(upsell_rate) * 100, 1) AS avg_upsell_rate_pct
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_orders`
WHERE date_key >= CURRENT_DATE() - 7
  AND landing_page_canonical != '(unknown)'
GROUP BY 1,2
HAVING SUM(total_units) >= 10  -- min volume filter
ORDER BY total_revenue DESC
LIMIT 20;

-- Platform performance comparison
SELECT
  platform_group,
  COUNT(DISTINCT landing_page_canonical) AS unique_lps,
  SUM(revenue_usd) AS total_revenue,
  SUM(total_units) AS total_orders,
  ROUND(SUM(revenue_usd) / SUM(total_units), 2) AS aov,
  ROUND(SUM(bump_units + oto_units) / SUM(core_units) * 100, 1) AS upsell_rate_pct
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_orders`
WHERE date_key >= CURRENT_DATE() - 30
  AND platform_group != 'Unknown'
GROUP BY 1
ORDER BY total_revenue DESC;


-- ============= CONVERSION ANALYSIS =============

-- Conversion funnel by landing page (last 7 days)
SELECT
  landing_page_canonical,
  lp_category,
  SUM(adv_views) AS adv_views,
  SUM(vsl_views) AS vsl_views, 
  SUM(order_views) AS order_views,
  SUM(total_units) AS orders,
  ROUND(AVG(adv_to_vsl_rate) * 100, 2) AS adv_to_vsl_pct,
  ROUND(AVG(vsl_to_order_rate) * 100, 2) AS vsl_to_order_pct,
  ROUND(AVG(order_completion_rate) * 100, 2) AS order_completion_pct,
  ROUND(AVG(overall_conversion_rate) * 100, 2) AS overall_conv_pct
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_combined`
WHERE date_key >= CURRENT_DATE() - 7
  AND landing_page_canonical != '(unknown)'
  AND total_views > 100  -- min volume
GROUP BY 1,2
ORDER BY SUM(total_units) DESC
LIMIT 15;

-- Best converting traffic sources
SELECT
  source_norm,
  platform_group,
  SUM(total_views) AS views,
  SUM(total_units) AS orders,
  SUM(revenue_usd) AS revenue,
  ROUND(AVG(overall_conversion_rate) * 100, 2) AS conversion_rate_pct,
  ROUND(SUM(revenue_usd) / SUM(total_views), 3) AS revenue_per_view
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_combined`
WHERE date_key >= CURRENT_DATE() - 14
  AND source_norm != '(unknown)'
GROUP BY 1,2
HAVING SUM(total_views) >= 1000  -- min volume
ORDER BY conversion_rate_pct DESC
LIMIT 20;


-- ============= CREATIVE ANALYSIS =============

-- Creative performance by type and audience
SELECT
  creative_type,
  audience_type,
  COUNT(DISTINCT term_norm) AS unique_ads,
  SUM(total_units) AS orders,
  SUM(revenue_usd) AS revenue,
  ROUND(SUM(revenue_usd) / COUNT(DISTINCT term_norm), 2) AS revenue_per_creative,
  ROUND(AVG(overall_conversion_rate) * 100, 2) AS avg_conversion_pct
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_combined`
WHERE date_key >= CURRENT_DATE() - 21
  AND creative_type != 'Unknown'
  AND audience_type != 'Unknown'
GROUP BY 1,2
HAVING SUM(total_views) >= 500
ORDER BY revenue_per_creative DESC;

-- Age group performance
SELECT
  age_group,
  platform_group,
  SUM(total_units) AS orders,
  SUM(revenue_usd) AS revenue,
  ROUND(AVG(revenue_per_unit), 2) AS aov,
  ROUND(AVG(overall_conversion_rate) * 100, 2) AS conversion_pct
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_combined`
WHERE date_key >= CURRENT_DATE() - 30
  AND age_group != 'Unknown'
GROUP BY 1,2
ORDER BY orders DESC;


-- ============= TIME-BASED ANALYSIS =============

-- Day of week performance  
SELECT
  day_name,
  weekend_flag,
  AVG(revenue_usd) AS avg_daily_revenue,
  AVG(total_units) AS avg_daily_orders,
  ROUND(AVG(overall_conversion_rate) * 100, 2) AS avg_conversion_pct
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_combined`
WHERE date_key >= CURRENT_DATE() - 60
GROUP BY 1,2
ORDER BY avg_daily_revenue DESC;

-- Monthly trends by platform
SELECT
  yyyymm,
  platform_group,
  SUM(revenue_usd) AS monthly_revenue,
  SUM(total_units) AS monthly_orders,
  COUNT(DISTINCT date_key) AS active_days,
  ROUND(SUM(revenue_usd) / COUNT(DISTINCT date_key), 2) AS avg_daily_revenue
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_combined`
WHERE date_key >= '2024-01-01'
  AND platform_group IN ('Meta', 'Google', 'ByteDance')
GROUP BY 1,2
ORDER BY yyyymm DESC, monthly_revenue DESC;


-- ============= DATA QUALITY MONITORING =============

-- Check for missing data patterns
SELECT
  date_key,
  COUNT(*) AS total_rows,
  COUNTIF(landing_page_canonical = '(unknown)') AS unknown_lp,
  COUNTIF(source_norm = '(unknown)') AS unknown_source,
  COUNTIF(term_norm = '(unknown)') AS unknown_term,
  ROUND(COUNTIF(landing_page_canonical = '(unknown)') / COUNT(*) * 100, 1) AS pct_unknown_lp
FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_orders`
WHERE date_key >= CURRENT_DATE() - 14
GROUP BY 1
ORDER BY date_key DESC;

-- Volume anomaly detection (simple)
WITH daily_stats AS (
  SELECT
    date_key,
    SUM(revenue_usd) AS daily_revenue,
    SUM(total_units) AS daily_orders,
    SUM(total_views) AS daily_views
  FROM `arei-facebook-data.AWSLY_GOLD_DATA.mart_lp_day_anytrack_combined`
  WHERE date_key >= CURRENT_DATE() - 30
  GROUP BY 1
),
stats_with_avg AS (
  SELECT *,
    AVG(daily_revenue) OVER (ORDER BY date_key ROWS BETWEEN 6 PRECEDING AND 1 PRECEDING) AS avg_revenue_7d,
    AVG(daily_orders) OVER (ORDER BY date_key ROWS BETWEEN 6 PRECEDING AND 1 PRECEDING) AS avg_orders_7d
  FROM daily_stats
)
SELECT
  date_key,
  daily_revenue,
  ROUND(avg_revenue_7d, 2) AS avg_7d,
  ROUND((daily_revenue - avg_revenue_7d) / avg_revenue_7d * 100, 1) AS revenue_change_pct,
  CASE 
    WHEN ABS(daily_revenue - avg_revenue_7d) / avg_revenue_7d > 0.5 THEN '🚨 ANOMALY'
    WHEN ABS(daily_revenue - avg_revenue_7d) / avg_revenue_7d > 0.25 THEN '⚠️ WATCH'
    ELSE '✅ NORMAL'
  END AS status
FROM stats_with_avg
WHERE avg_revenue_7d IS NOT NULL
ORDER BY date_key DESC;
