-- =====================================================
-- ENHANCED FB SPEND SOURCE: v5_2 with Dual URL Enrichment
-- Combines fb_url_audit_enrichment_v2 + links_from_fb_reports_v2
-- =====================================================
-- Fixes data freshness gaps and improves URL coverage
-- Uses deduplication to prevent fanout while maximizing enrichment

CREATE OR REPLACE TABLE `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5_2` AS

WITH 
-- Base table with current enrichment from fb_url_audit_enrichment_v2
current_enrichment AS (
  SELECT * FROM `arei-facebook-data.AWSLY_DATA_DEV.fb_dataset_ad_level_spend_by_day_v5`
),

-- Additional enrichment from links_from_fb_reports_v2 (better coverage)
links_enrichment AS (
  SELECT 
    account_group,
    REGEXP_REPLACE(extracted_path, r'^/', '') AS clean_extracted_path,
    COUNT(*) AS frequency,
    MAX(reporting_starts) AS latest_report_date
  FROM `arei-facebook-data.AWSLY_BRONZE_DATA.links_from_fb_reports_v2`
  WHERE extracted_path IS NOT NULL 
    AND extracted_path != ''
    AND extracted_path != '/'
  GROUP BY 1, 2
),

-- Deduplicated links enrichment (prefer most frequent path per account)
deduped_links AS (
  SELECT 
    account_group,
    clean_extracted_path,
    frequency,
    latest_report_date,
    ROW_NUMBER() OVER (
      PARTITION BY account_group 
      ORDER BY frequency DESC, latest_report_date DESC
    ) AS rn
  FROM links_enrichment
),

-- Final enhanced dataset
enhanced_spend AS (
  SELECT 
    ce.*,
    
    -- Enhanced destination slug (prefer current, fallback to links)
    COALESCE(
      NULLIF(TRIM(ce.destination_slug), ''),
      dl.clean_extracted_path
    ) AS enhanced_destination_slug,
    
    -- Enrichment metadata
    CASE 
      WHEN NULLIF(TRIM(ce.destination_slug), '') IS NOT NULL THEN 'audit_enrichment'
      WHEN dl.clean_extracted_path IS NOT NULL THEN 'links_enrichment'
      ELSE 'no_enrichment'
    END AS enrichment_source,
    
    -- Quality indicators
    dl.frequency AS links_frequency,
    dl.latest_report_date AS links_latest_date

  FROM current_enrichment ce
  LEFT JOIN deduped_links dl 
    ON ce.ad_account_yury = dl.account_group 
    AND dl.rn = 1
)

SELECT 
  -- All original columns
  date,
  ad_account,
  campaign_name,
  cleaned_ad_name,
  impressions,
  clicks,
  frequency,
  spend,
  cpm,
  cpc,
  ctr,
  inline_link_clicks,
  ad_account_yury,
  destination_slug AS original_destination_slug,
  extraction_method,
  extraction_status,
  match_quality,
  ad_id,
  campaign_id,
  adset_id,
  ads_account_id,
  enr_campaign_id,
  enr_campaign_name,
  enr_adset_id,
  enr_adset_name,
  
  -- Enhanced columns
  enhanced_destination_slug,
  enrichment_source,
  links_frequency,
  links_latest_date,
  
  -- Data quality flags
  CASE 
    WHEN enhanced_destination_slug IS NOT NULL THEN 'HAS_URL'
    ELSE 'NO_URL'
  END AS url_status,
  
  CASE 
    WHEN date > links_latest_date THEN 'POTENTIAL_GAP'
    ELSE 'COVERED'
  END AS freshness_status

FROM enhanced_spend
ORDER BY date DESC, spend DESC;
