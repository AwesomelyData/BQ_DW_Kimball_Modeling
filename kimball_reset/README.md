# Kimball AnyTrack Data Warehouse

A **schema-drift-proof**, **fanout-free** Kimball data warehouse for AnyTrack paid media analytics.

## 🎯 Problem Solved

**Before**: Raw table UNIONs failing due to schema drift (34 vs 32 columns), landing page variants causing data explosion (`landing-page-1`, `landing-page-1-1`, `landing-page-1-1-1`), and complex joins creating fanout issues.

**After**: Clean star schema with aggregate-first approach, canonical landing page keys, and guaranteed referential integrity.

## 🏗️ Architecture

```
Raw AnyTrack Events
       ↓
   Aggregate Each Table Individually (no schema conflicts)
       ↓
   UNION Uniform Results  
       ↓
   Silver Facts & Dimensions
       ↓
   Gold Marts (BI-ready)
```

### Silver Layer (Facts & Dimensions)
- **`fact_orders_daily`** - Revenue events (purchases, bumps, OTOs)
- **`fact_pageviews_daily`** - Traffic events (adv, vsl, landing, order pages)
- **`dim_date`** - Calendar dimension with business attributes
- **`dim_landing_page`** - Canonical landing pages with categorization
- **`dim_source`** - Traffic sources with platform grouping
- **`dim_term`** - Ad terms with creative/audience classification

### Gold Layer (BI Marts)
- **`mart_lp_day_anytrack_orders`** - Revenue analysis by LP/day
- **`mart_lp_day_anytrack_pageviews`** - Traffic analysis by LP/day  
- **`mart_lp_day_anytrack_combined`** - Conversion funnel analysis

## 🚀 Quick Start

1. **Deploy the warehouse:**
   ```bash
   cd kimball_reset/
   ./deploy.sh
   ```

2. **Validate the data:**
   ```sql
   -- Run in BigQuery
   source 10_sanity_checks.sql
   ```

3. **Try example queries:**
   ```sql
   -- Run in BigQuery  
   source 12_example_queries.sql
   ```

## 📊 Key Features

### ✅ **Schema Drift Immune**
- Each raw table aggregated separately with only its available columns
- Missing `mainattribution.source/term` → automatically maps to "Unknown" 
- No more column count mismatches in UNIONs

### ✅ **Landing Page Canonicalization**
- `landing-page-name-1` and `landing-page-name-1-1` → same `lp_key`
- Eliminates CloudFlare/Facebook URL suffix variants
- Consistent reporting across all variants

### ✅ **Fanout-Proof Design**
- **Unique grain**: `(date, lp_key, source_key, term_key)` for orders
- **Surrogate keys** prevent accidental joins on strings
- **Referential integrity** guaranteed between facts and dimensions

### ✅ **Performance Optimized**
- **Partitioned** by date for query speed
- **Clustered** by high-cardinality keys  
- **Pre-aggregated** daily grain reduces scan volumes

## 📈 Business Value

### Revenue Analysis
- Daily/weekly/monthly revenue trends by landing page
- Platform performance comparison (Meta vs Google vs TikTok)
- Upsell rate analysis (bumps + OTOs vs core purchases)

### Conversion Optimization  
- Funnel analysis: ADV → VSL → Order → Purchase
- Landing page conversion rates by traffic source
- Creative performance by audience type and age group

### Traffic Attribution
- Source/medium performance with clean attribution
- Creative type effectiveness (video vs image vs carousel)
- Day-of-week and seasonal patterns

## 🔧 Deployment Order

| Step | File | Description |
|------|------|-------------|
| 1 | `00_shared_functions.sql` | Normalization UDFs |
| 2 | `01_fact_orders_daily.sql` | Orders fact table |
| 3 | `02_fact_pageviews_daily.sql` | Pageviews fact table |
| 4 | `03_dim_date.sql` | Date dimension |
| 5 | `04_dim_landing_page.sql` | Landing page dimension |
| 6 | `05_dim_source.sql` | Source dimension |
| 7 | `06_dim_term.sql` | Term dimension |
| 8 | `07_gold_mart_orders.sql` | Orders mart |
| 9 | `08_gold_mart_pageviews.sql` | Pageviews mart |
| 10 | `09_gold_mart_combined.sql` | Combined mart |

## 🔍 Data Quality

The warehouse includes comprehensive validation:

- **Grain uniqueness** - No duplicate fact combinations
- **Referential integrity** - All FKs exist in dimensions
- **Business logic** - Revenue/conversion rates make sense
- **Freshness monitoring** - Alerts if data is stale
- **Unknown rates** - Track data quality over time

## 🔄 Incremental Processing

Built for daily incremental updates:

```sql
-- Add to fact table builds for incremental processing
WHERE DATE(TIMESTAMP(eventtime), 'America/New_York') = CURRENT_DATE() - 1
```

- **Partition pruning** reduces scan costs
- **Dimensions rebuild** from updated facts (lightweight)
- **dbt/Airflow ready** for scheduling

## 📚 Documentation

- **[Deployment Guide](11_deploy_order.md)** - Step-by-step setup
- **[Example Queries](12_example_queries.sql)** - Common business questions
- **[Validation Checks](10_sanity_checks.sql)** - Data quality monitoring

## 🎯 Next Steps

1. **Test with recent data** (last 7 days)
2. **Compare with existing reports** to validate metrics
3. **Connect to BI tools** (Looker, Tableau, etc.)
4. **Add automated scheduling** for daily updates
5. **Extend to other platforms** (TikTok, Google) using same pattern

---

*Built following Kimball dimensional modeling best practices with modern BigQuery optimizations.*
