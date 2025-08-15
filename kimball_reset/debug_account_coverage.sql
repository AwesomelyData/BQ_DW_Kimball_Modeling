-- =====================================================
-- DEBUG: Check FB Account Coverage vs Expected Accounts
-- Compare what's in our data vs the 16 accounts we should have
-- =====================================================

WITH expected_accounts AS (
  SELECT account_id, account_name FROM UNNEST([
    STRUCT('4022566758069144' AS account_id, 'IN1' AS account_name),
    ('5485667568166201', 'APP2'),
    ('294106705013042', 'APP3'),
    ('427327135263004', 'FBF1'),
    ('1551395825294055', 'GEN1'),
    ('1147227329461339', 'ODF1'),
    ('525411196218006', 'TY2'),
    ('361517792554200', 'ODF2'),
    ('3136190503262553', 'ODF3'),
    ('793814795403709', 'ODF4'),
    ('109349775458606', 'PF1'),
    ('5890531374376113', 'PF2'),
    ('542329463371555', 'TCS1'),
    ('2593612090906527', 'TCS2'),
    ('529982694342141', 'TCS3'),
    ('509062589871148', 'TY1')
  ])
),

actual_accounts AS (
  SELECT 
    REGEXP_REPLACE(ads_account_id, r'^act_', '') AS clean_account_id,
    ads_account_id,
    ad_account_yury,
    SUM(SAFE_CAST(spend AS FLOAT64)) AS total_spend,
    COUNT(*) AS records,
    MIN(date) AS first_date,
    MAX(date) AS last_date
  FROM `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5_2`
  WHERE date >= '2025-08-01' AND date <= '2025-08-14'
  GROUP BY 1, 2, 3
)

SELECT 
  'ACCOUNT_COVERAGE' AS analysis_type,
  e.account_name AS expected_account,
  e.account_id AS expected_id,
  a.ads_account_id AS actual_id,
  a.ad_account_yury AS account_group,
  COALESCE(a.total_spend, 0) AS spend_captured,
  COALESCE(a.records, 0) AS records_count,
  a.first_date,
  a.last_date,
  CASE 
    WHEN a.ads_account_id IS NULL THEN 'MISSING'
    WHEN a.total_spend = 0 THEN 'NO_SPEND'
    ELSE 'ACTIVE'
  END AS status
FROM expected_accounts e
LEFT JOIN actual_accounts a 
  ON e.account_id = a.clean_account_id

UNION ALL

SELECT 
  'UNEXPECTED_ACCOUNTS' AS analysis_type,
  NULL AS expected_account,
  NULL AS expected_id,
  a.ads_account_id,
  a.ad_account_yury,
  a.total_spend,
  a.records,
  a.first_date,
  a.last_date,
  'UNEXPECTED' AS status
FROM actual_accounts a
WHERE REGEXP_REPLACE(a.ads_account_id, r'^act_', '') NOT IN (
  SELECT account_id FROM expected_accounts
)

ORDER BY analysis_type, spend_captured DESC;
