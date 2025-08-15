-- =====================================================
-- FIND MISSING ACCOUNTS: Check if they exist elsewhere
-- Look for the 9 missing accounts in other FB data sources
-- =====================================================

WITH missing_accounts AS (
  SELECT account_id, account_name FROM UNNEST([
    STRUCT('427327135263004' AS account_id, 'FBF1' AS account_name),
    ('1551395825294055', 'GEN1'),
    ('1147227329461339', 'ODF1'),
    ('525411196218006', 'TY2'),
    ('3136190503262553', 'ODF3'),
    ('793814795403709', 'ODF4'),
    ('5890531374376113', 'PF2'),
    ('2593612090906527', 'TCS2'),
    ('529982694342141', 'TCS3')
  ])
)

-- Check links_from_fb_reports_v2 for missing accounts
SELECT 
  'links_from_fb_reports_v2' AS source_table,
  m.account_name,
  m.account_id,
  COUNT(*) AS records_found,
  SUM(SAFE_CAST(amount_spent_usd AS FLOAT64)) AS total_spend,
  MIN(reporting_starts) AS first_date,
  MAX(reporting_ends) AS last_date
FROM missing_accounts m
LEFT JOIN `arei-facebook-data.AWSLY_BRONZE_DATA.links_from_fb_reports_v2` l
  ON (l.account_group LIKE '%' || m.account_id || '%' 
      OR l.account_group = m.account_name)
WHERE l.reporting_starts >= '2025-08-01'
  AND l.reporting_ends <= '2025-08-14'
GROUP BY 1, 2, 3

UNION ALL

-- Check original fb_dataset_ad_level_spend_by_day_v5 (without _v5_2)
SELECT 
  'fb_dataset_ad_level_spend_by_day_v5' AS source_table,
  m.account_name,
  m.account_id,
  COUNT(*) AS records_found,
  SUM(SAFE_CAST(spend AS FLOAT64)) AS total_spend,
  MIN(date) AS first_date,
  MAX(date) AS last_date
FROM missing_accounts m
LEFT JOIN `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5` f
  ON (f.ads_account_id LIKE '%' || m.account_id || '%' 
      OR f.ad_account_yury = m.account_name)
WHERE f.date >= '2025-08-01'
  AND f.date <= '2025-08-14'
GROUP BY 1, 2, 3

ORDER BY source_table, total_spend DESC;
