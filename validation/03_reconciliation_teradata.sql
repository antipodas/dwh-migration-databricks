-- Reconciliation of the Teradata domain (EDW Marketing): converted object vs independent calculation on staging.
-- Each check returns converted, reference and OK/KO. Designed to run in the SQL Editor during the live demo.
WITH
c1 AS (SELECT 'v_current_customer: 1 row per customer' AS control,
              (SELECT COUNT(*) FROM dwh_migration.edw_mkt.v_current_customer) AS converted,
              (SELECT COUNT(DISTINCT customer_id) FROM dwh_migration.edw_stg.customer_hist) AS reference, 0 AS tolerance),
c2 AS (SELECT 'v_current_customer: latest version (QUALIFY)' AS control,
              (SELECT COUNT(*) FROM dwh_migration.edw_mkt.v_current_customer WHERE load_date = DATE'2026-10-15') AS converted,
              (SELECT COUNT(*) FROM dwh_migration.edw_stg.customer_hist WHERE load_user = 'ETL_DAILY') AS reference, 0 AS tolerance),
c3 AS (SELECT 'usage_monthly 202609: customers' AS control,
              (SELECT COUNT(*) FROM dwh_migration.edw_mkt.usage_monthly WHERE period = '202609') AS converted,
              (SELECT COUNT(DISTINCT customer_id) FROM dwh_migration.edw_stg.daily_usage
                WHERE usage_date BETWEEN DATE'2026-09-01' AND DATE'2026-09-30') AS reference, 0 AS tolerance),
c4 AS (SELECT 'usage_monthly 202609: total GB' AS control,
              (SELECT ROUND(SUM(data_gb), 1) FROM dwh_migration.edw_mkt.usage_monthly WHERE period = '202609') AS converted,
              (SELECT ROUND(SUM(data_mb) / 1024, 1) FROM dwh_migration.edw_stg.daily_usage
                WHERE usage_date BETWEEN DATE'2026-09-01' AND DATE'2026-09-30') AS reference,
              0.5 AS tolerance),  -- per-row rounding: DECIMAL(12,3) per customer before summing (same as in Teradata)
c5 AS (SELECT 'response_campaign: contacts' AS control,
              (SELECT COUNT(*) FROM dwh_migration.edw_mkt.response_campaign) AS converted,
              (SELECT COUNT(*) FROM dwh_migration.edw_stg.campaign_contact WHERE contact_date <= DATE'2026-10-31') AS reference, 0 AS tolerance),
c6 AS (SELECT 'response_campaign: sales (EUR)' AS control,
              (SELECT SUM(sales_amount) FROM dwh_migration.edw_mkt.response_campaign) AS converted,
              (SELECT SUM(sales_amount) FROM dwh_migration.edw_stg.campaign_contact WHERE contact_date <= DATE'2026-10-31') AS reference, 0 AS tolerance),
c7 AS (SELECT 'segment_value 202609: billing (EUR)' AS control,
              (SELECT SUM(billing_amount) FROM dwh_migration.edw_mkt.segment_value WHERE period = '202609') AS converted,
              (SELECT SUM(total_amount) FROM dwh_migration.edw_stg.invoice WHERE period = '202609') AS reference, 0 AS tolerance),
c8 AS (SELECT 'segment_value: deciles 1..10 (QUANTILE->NTILE)' AS control,
              (SELECT COUNT(DISTINCT value_decile) FROM dwh_migration.edw_mkt.segment_value WHERE period = '202609') AS converted,
              10 AS reference, 0 AS tolerance),
c9 AS (SELECT 'segment_value: tier HIGH = deciles 9-10' AS control,
              (SELECT COUNT(*) FROM dwh_migration.edw_mkt.segment_value WHERE period = '202609' AND value_tier = 'HIGH') AS converted,
              (SELECT COUNT(*) FROM dwh_migration.edw_mkt.segment_value WHERE period = '202609' AND value_decile >= 9) AS reference, 0 AS tolerance),
c10 AS (SELECT 'v_kpi_campaigns: sales = sum of responses' AS control,
              (SELECT SUM(sales) FROM dwh_migration.edw_mkt.v_kpi_campaigns) AS converted,
              (SELECT coalesce(SUM(sales_amount), 0) FROM dwh_migration.edw_mkt.response_campaign) AS reference, 0 AS tolerance)
SELECT control, CAST(converted AS STRING) AS converted, CAST(reference AS STRING) AS reference,
       CAST(tolerance AS STRING) AS tolerance,
       CASE WHEN converted = reference THEN 'OK'
            WHEN abs(converted - reference) <= tolerance THEN 'OK (tolerance)'
            ELSE 'KO' END AS result
FROM (SELECT * FROM c1 UNION ALL SELECT * FROM c2 UNION ALL SELECT * FROM c3 UNION ALL SELECT * FROM c4
      UNION ALL SELECT * FROM c5 UNION ALL SELECT * FROM c6 UNION ALL SELECT * FROM c7 UNION ALL SELECT * FROM c8
      UNION ALL SELECT * FROM c9 UNION ALL SELECT * FROM c10);
