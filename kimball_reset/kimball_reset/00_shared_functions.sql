-- =====================================================
-- SHARED NORMALIZATION FUNCTIONS
-- For Kimball-style AnyTrack data warehouse
-- =====================================================
-- These functions provide consistent normalization across all fact and dimension tables
-- Run this first to create reusable UDFs

-- Normalize a path-like slug (landing page paths)
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._lp_norm`(p STRING) AS (
  LOWER(REGEXP_REPLACE(TRIM(p), r'^/+|/+$', ''))
);

-- Canonicalize: strip CF/FB suffix artifacts like -1 or -1-1
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(p STRING) AS (
  REGEXP_REPLACE(`arei-facebook-data.AWSLY_SILVER_DATA._lp_norm`(p), r'(?:-\d+)+$', '')
);

-- Surrogate key from canonical form (0 = Unknown)
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._lp_key`(p STRING) AS (
  COALESCE(CAST(ABS(FARM_FINGERPRINT(NULLIF(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(p), ''))) AS INT64), 0)
);

-- Source / term cleaners → NULL if unusable
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._clean`(s STRING) AS (
  NULLIF(LOWER(TRIM(s)), '')
);

-- Generate source key from cleaned string
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._source_key`(s STRING) AS (
  COALESCE(CAST(ABS(FARM_FINGERPRINT(`arei-facebook-data.AWSLY_SILVER_DATA._clean`(s))) AS INT64), 0)
);

-- Extract simplified term from cleaned ad name (campaign-level grouping)
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._term_simple`(s STRING) AS (
  COALESCE(
    -- Extract the core campaign identifier before creative variations
    REGEXP_EXTRACT(LOWER(TRIM(s)), r'^([^-]+-[^-]+-[^-]+-[^-]+-[^-]+-[^-]+-[^-]+)'),
    -- Fallback to first part of campaign name
    REGEXP_EXTRACT(LOWER(TRIM(s)), r'^([^_]+_[^_]+)'),
    -- Final fallback
    LOWER(TRIM(s))
  )
);

-- Generate term key from simplified term (not full cleaned_ad_name)
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._term_key`(s STRING) AS (
  COALESCE(CAST(ABS(FARM_FINGERPRINT(`arei-facebook-data.AWSLY_SILVER_DATA._term_simple`(s))) AS INT64), 0)
);

-- Account ID to canonical source name mapper
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._account_id_to_source`(account_id STRING) AS (
  CASE TRIM(account_id)
    WHEN '4022566758069144' THEN 'arei_yv_in_fb'   -- IN1
    WHEN '5485667568166201' THEN 'arei_yv_app_fb'  -- APP2  
    WHEN '294106705013042'  THEN 'arei_yv_app_fb'  -- APP3
    WHEN '427327135263004'  THEN 'arei_yv_gen_fb'  -- FBF1 (assuming GEN)
    WHEN '1551395825294055' THEN 'arei_yv_gen_fb'  -- GEN1
    WHEN '1147227329461339' THEN 'arei_yv_odf_fb'  -- ODF1
    WHEN '525411196218006'  THEN 'arei_yv_ty_fb'   -- TY2
    WHEN '361517792554200'  THEN 'arei_yv_odf_fb'  -- ODF2
    WHEN '3136190503262553' THEN 'arei_yv_odf_fb'  -- ODF3
    WHEN '793814795403709'  THEN 'arei_yv_odf_fb'  -- ODF4
    WHEN '109349775458606'  THEN 'arei_yv_pf_fb'   -- PF1
    WHEN '5890531374376113' THEN 'arei_yv_pf_fb'   -- PF2
    WHEN '542329463371555'  THEN 'arei_yv_tcs_fb'  -- TCS1
    WHEN '2593612090906527' THEN 'arei_yv_tcs_fb'  -- TCS2
    WHEN '529982694342141'  THEN 'arei_yv_tcs_fb'  -- TCS3
    WHEN '509062589871148'  THEN 'arei_yv_ty_fb'   -- TY1
    -- Handle 'act_' prefix
    WHEN 'act_4022566758069144' THEN 'arei_yv_in_fb'
    WHEN 'act_5485667568166201' THEN 'arei_yv_app_fb'
    WHEN 'act_294106705013042'  THEN 'arei_yv_app_fb'
    WHEN 'act_427327135263004'  THEN 'arei_yv_gen_fb'
    WHEN 'act_1551395825294055' THEN 'arei_yv_gen_fb'
    WHEN 'act_1147227329461339' THEN 'arei_yv_odf_fb'
    WHEN 'act_525411196218006'  THEN 'arei_yv_ty_fb'
    WHEN 'act_361517792554200'  THEN 'arei_yv_odf_fb'
    WHEN 'act_3136190503262553' THEN 'arei_yv_odf_fb'
    WHEN 'act_793814795403709'  THEN 'arei_yv_odf_fb'
    WHEN 'act_109349775458606'  THEN 'arei_yv_pf_fb'
    WHEN 'act_5890531374376113' THEN 'arei_yv_pf_fb'
    WHEN 'act_542329463371555'  THEN 'arei_yv_tcs_fb'
    WHEN 'act_2593612090906527' THEN 'arei_yv_tcs_fb'
    WHEN 'act_529982694342141'  THEN 'arei_yv_tcs_fb'
    WHEN 'act_509062589871148'  THEN 'arei_yv_ty_fb'
    ELSE NULL
  END
);

-- Enhanced source mapper with account ID support
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._source_map`(
  acct STRING,     -- account name or ID  
  lp STRING        -- landing page for fallback
) RETURNS STRING AS (
  COALESCE(
    -- Try account ID mapping first (most reliable)
    `arei-facebook-data.AWSLY_SILVER_DATA._account_id_to_source`(acct),
    -- Direct canonical matches
    CASE LOWER(TRIM(acct))
      WHEN 'arei_yv_pf_fb'  THEN 'arei_yv_pf_fb'
      WHEN 'arei_yv_ty_fb'  THEN 'arei_yv_ty_fb'
      WHEN 'arei_yv_app_fb' THEN 'arei_yv_app_fb'
      WHEN 'arei_yv_in_fb'  THEN 'arei_yv_in_fb'
      WHEN 'arei_yv_tcs_fb' THEN 'arei_yv_tcs_fb'
      WHEN 'arei_yv_odf_fb' THEN 'arei_yv_odf_fb'
      WHEN 'arei_yv_gen_fb' THEN 'arei_yv_gen_fb'
      WHEN 'arei_yv_ja_fb'  THEN 'arei_yv_ja_fb'
      ELSE NULL
    END,
    -- Landing page heuristic fallback
    CASE
      WHEN REGEXP_CONTAINS(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(lp), r'(^|/)pf')  THEN 'arei_yv_pf_fb'
      WHEN REGEXP_CONTAINS(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(lp), r'(^|/)ty')  THEN 'arei_yv_ty_fb'
      WHEN REGEXP_CONTAINS(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(lp), r'(^|/)app') THEN 'arei_yv_app_fb'
      WHEN REGEXP_CONTAINS(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(lp), r'(^|/)in')  THEN 'arei_yv_in_fb'
      WHEN REGEXP_CONTAINS(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(lp), r'(^|/)tcs|tosp') THEN 'arei_yv_tcs_fb'
      WHEN REGEXP_CONTAINS(`arei-facebook-data.AWSLY_SILVER_DATA._lp_canon`(lp), r'(^|/)odf') THEN 'arei_yv_odf_fb'
      ELSE NULL
    END
  )
);

-- Extract campaign ID from AnyTrack mainattribution.campaign or use FB campaign_id directly
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._extract_campaign_id`(
  fb_campaign_id STRING,           -- FB campaign_id (direct)
  anytrack_campaign STRING,        -- mainattribution.campaign from AnyTrack
  anytrack_utm_campaign STRING     -- customparams.utm_campaign from AnyTrack
) AS (
  COALESCE(
    -- Use FB campaign_id if available (most reliable)
    NULLIF(TRIM(fb_campaign_id), ''),
    -- Extract campaign ID from mainattribution.campaign
    NULLIF(TRIM(anytrack_campaign), ''),
    -- Fallback to utm_campaign
    NULLIF(TRIM(anytrack_utm_campaign), '')
  )
);

-- Campaign key generation (replaces term key for less granular grouping)
CREATE OR REPLACE FUNCTION `arei-facebook-data.AWSLY_SILVER_DATA._campaign_key`(campaign_id STRING) AS (
  COALESCE(CAST(ABS(FARM_FINGERPRINT(NULLIF(TRIM(campaign_id), ''))) AS INT64), 0)
);
