-- =====================================================
-- DIMENSION TABLE: Date
-- Standard date dimension with useful attributes
-- =====================================================

CREATE OR REPLACE TABLE `arei-facebook-data.AWSLY_SILVER_DATA.dim_date` AS
SELECT 
  d AS date_key,
  EXTRACT(YEAR FROM d) AS year,
  EXTRACT(MONTH FROM d) AS month,
  EXTRACT(DAY FROM d) AS day_of_month,
  EXTRACT(DAYOFWEEK FROM d) AS dow,
  EXTRACT(DAYOFYEAR FROM d) AS day_of_year,
  EXTRACT(WEEK FROM d) AS week_of_year,
  EXTRACT(QUARTER FROM d) AS quarter,
  FORMAT_DATE('%Y-%m', d) AS yyyymm,
  FORMAT_DATE('%Y-Q%Q', d) AS yyyy_quarter,
  FORMAT_DATE('%A', d) AS day_name,
  FORMAT_DATE('%B', d) AS month_name,
  CASE 
    WHEN EXTRACT(DAYOFWEEK FROM d) IN (1, 7) THEN 'Weekend'
    ELSE 'Weekday'
  END AS weekend_flag,
  -- US fiscal year (Oct 1 - Sep 30)
  CASE 
    WHEN EXTRACT(MONTH FROM d) >= 10 THEN EXTRACT(YEAR FROM d) + 1
    ELSE EXTRACT(YEAR FROM d)
  END AS fiscal_year
FROM UNNEST(GENERATE_DATE_ARRAY(DATE '2022-01-01', DATE '2030-12-31')) d;
