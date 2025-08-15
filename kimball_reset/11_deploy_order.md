# Kimball AnyTrack Data Warehouse Deployment

## Overview
This Kimball-style data warehouse solves the schema drift and fanout issues by using an **aggregate-first, then-union** approach. Instead of unioning raw tables with mismatched schemas, we aggregate each table individually to a consistent schema, then union the uniform results.

## Deployment Order

Run the SQL files in this exact order:

### 1. Shared Functions (Required First)
```sql
-- Creates reusable UDFs for normalization
source 00_shared_functions.sql
```

### 2. Fact Tables (Silver Layer)
```sql  
-- Orders fact table - aggregates all purchase types with source mapping
source 01_fact_orders_daily.sql

-- FB spend fact table - window allocation with source mapping  
source 01b_fact_fb_spend_daily.sql

-- Pageviews fact table - aggregates all pageview types  
source 02_fact_pageviews_daily.sql
```

### 3. Dimension Tables (Silver Layer)
```sql
-- Date dimension with calendar attributes
source 03_dim_date.sql

-- Landing page dimension built from facts
source 04_dim_landing_page.sql

-- Source dimension with platform categorization
source 05_dim_source.sql

-- Term dimension with creative/audience classification
source 06_dim_term.sql
```

### 4. Gold Marts (Gold Layer)
```sql
-- Orders mart for revenue analysis
source 07_gold_mart_orders.sql

-- Pageviews mart for traffic analysis  
source 08_gold_mart_pageviews.sql

-- Combined mart for conversion analysis
source 09_gold_mart_combined.sql

-- Unified FB mart with spend+revenue (zero-filled, BI-ready)
source 10_gold_mart_fb_unified.sql
```

### 5. Validation (Optional but Recommended)
```sql
-- Run data quality checks
source 10_sanity_checks.sql

-- Check spend/revenue alignment
source 11_alignment_validation.sql
```

## Key Benefits

### ✅ **No More Schema Drift Pain**
- Each table is aggregated individually with only the columns it has
- Missing `mainattribution.source/term` → automatically maps to Unknown (key = 0)
- No more "34 vs 32 column" union failures

### ✅ **Canonical Landing Page Keys**  
- Strips CF/FB suffix artifacts like `-1`, `-1-1`, `-1-1-1`
- `landing-page-name-1` and `landing-page-name-1-1` → same `lp_key`
- Consistent aggregation across all variants

### ✅ **Clean Kimball Design**
- **4 conformed dimensions**: date, landing_page, source, term
- **3 fact families**: orders (revenue), spend (FB), and pageviews (traffic)  
- **Daily grain** for easy joining and analysis
- **Surrogate keys** for performance and flexibility
- **Source mapping** aligns short names (pf, ty) with canonical names

### ✅ **Fanout-Proof**
- Each fact table has a unique grain with no duplicates
- Dimensions built from facts ensure referential integrity
- Clean star schema ready for BI tools

## Data Flow

```
Raw AnyTrack Tables 
    ↓ (aggregate each individually)
Uniform Daily Aggregates
    ↓ (UNION ALL)
Silver Fact Tables
    ↓ (join with)
Silver Dimension Tables  
    ↓ (create)
Gold Marts (ready for Looker/BI)
```

## Validation Checklist

After deployment, verify:

- [ ] No duplicate grain combinations in fact tables
- [ ] All fact keys exist in corresponding dimensions  
- [ ] Unknown rates are reasonable (< 20% ideally)
- [ ] Revenue metrics make business sense
- [ ] Recent data is present (within 3 days)
- [ ] Canonicalization reduced LP variants significantly

## Incremental Updates

This design supports incremental processing:

1. **Daily refresh**: Add `WHERE date_key = CURRENT_DATE() - 1` to fact table builds
2. **Dimension refresh**: Rebuild dims from updated facts (they're lightweight)
3. **Partition pruning**: All fact tables partitioned by `date_key` for performance

## Next Steps

1. **Test with recent data**: Run on last 7 days first
2. **Validate business metrics**: Compare totals with existing reports  
3. **Add to dbt/scheduling**: Automate daily refreshes
4. **Extend**: Add TikTok/Google data using same pattern
5. **Connect BI**: Point Looker/Tableau to gold marts
