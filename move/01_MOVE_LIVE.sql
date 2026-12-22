-- =====================================================================
-- STEP 5 · MOVE AND TEST: data to Delta and parity with evidence   (about 10 min live)
-- Run each STEP with the cursor inside it and Cmd+Shift+Enter.
--   5.1  What the source has left in the landing zone (TPT extracts + manifest)
--   5.2  Load to Delta with COPY INTO (idempotent: if re-run, it does not duplicate)
--   5.3  Load checks: rows, control sum and hash per table against the source manifest
--   5.4  Parity of the converted code: validation/03_reconciliation_teradata.sql (10 checks)
--   5.5  Wave decision: GO / ADJUST / STOP
-- In production: Lakeflow Connect (managed CDC) or Federation to coexist with the source (slides 19-20).
-- =====================================================================

-- STEP 5.1 · What the source left in the landing zone
LIST '/Volumes/dwh_migration/landing/teradata_extracts/';

SELECT * FROM dwh_migration.landing.extraction_manifest ORDER BY table_name;

-- STEP 5.2 · Load to Delta (Unity Catalog). The target tables already have the converted DDL (exact types).
CREATE SCHEMA IF NOT EXISTS dwh_migration.edw_load COMMENT 'EDW_STG loaded from the source extracts';
CREATE TABLE IF NOT EXISTS dwh_migration.edw_load.customer_hist     LIKE dwh_migration.edw_stg.customer_hist;
CREATE TABLE IF NOT EXISTS dwh_migration.edw_load.daily_usage       LIKE dwh_migration.edw_stg.daily_usage;
CREATE TABLE IF NOT EXISTS dwh_migration.edw_load.campaign          LIKE dwh_migration.edw_stg.campaign;
CREATE TABLE IF NOT EXISTS dwh_migration.edw_load.campaign_contact LIKE dwh_migration.edw_stg.campaign_contact;
CREATE TABLE IF NOT EXISTS dwh_migration.edw_load.invoice          LIKE dwh_migration.edw_stg.invoice;

COPY INTO dwh_migration.edw_load.customer_hist
FROM (SELECT customer_id::INT, tax_id, name, segment_code, province, signup_date::DATE, load_date::DATE, load_user
      FROM '/Volumes/dwh_migration/landing/teradata_extracts/customer_hist')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

COPY INTO dwh_migration.edw_load.daily_usage
FROM (SELECT customer_id::INT, usage_date::DATE, data_mb::DECIMAL(15,3), voice_minutes::DECIMAL(12,2),
             sms_count::INT, extra_amount::DECIMAL(12,4)
      FROM '/Volumes/dwh_migration/landing/teradata_extracts/daily_usage')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

COPY INTO dwh_migration.edw_load.campaign
FROM (SELECT campaign_id::INT, campaign_name, channel, start_date::DATE, end_date::DATE, total_cost::DECIMAL(12,2)
      FROM '/Volumes/dwh_migration/landing/teradata_extracts/campaign')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

COPY INTO dwh_migration.edw_load.campaign_contact
FROM (SELECT campaign_id::INT, customer_id::INT, contact_date::DATE, channel, response, sales_amount::DECIMAL(10,2)
      FROM '/Volumes/dwh_migration/landing/teradata_extracts/campaign_contact')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

COPY INTO dwh_migration.edw_load.invoice
FROM (SELECT invoice_id::BIGINT, customer_id::INT, period, issue_date::DATE, total_amount::DECIMAL(12,2), payment_status
      FROM '/Volumes/dwh_migration/landing/teradata_extracts/invoice')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

-- STEP 5.3 · Load checks: what arrives in Delta against what the source reports
CREATE OR REPLACE TABLE dwh_migration.landing.load_controls AS
WITH target AS (
  SELECT 'customer_hist' AS table_name, COUNT(*) AS rows, CAST(SUM(customer_id) AS DECIMAL(38,4)) AS control_sum,
         SUM(CAST(xxhash64(customer_id, tax_id, name, segment_code, province, signup_date, load_date, load_user) AS DECIMAL(38,0))) AS control_hash
  FROM dwh_migration.edw_load.customer_hist
  UNION ALL
  SELECT 'daily_usage', COUNT(*), CAST(SUM(data_mb) AS DECIMAL(38,4)),
         SUM(CAST(xxhash64(customer_id, usage_date, data_mb, voice_minutes, sms_count, extra_amount) AS DECIMAL(38,0)))
  FROM dwh_migration.edw_load.daily_usage
  UNION ALL
  SELECT 'campaign', COUNT(*), CAST(SUM(total_cost) AS DECIMAL(38,4)),
         SUM(CAST(xxhash64(campaign_id, campaign_name, channel, start_date, end_date, total_cost) AS DECIMAL(38,0)))
  FROM dwh_migration.edw_load.campaign
  UNION ALL
  SELECT 'campaign_contact', COUNT(*), CAST(SUM(sales_amount) AS DECIMAL(38,4)),
         SUM(CAST(xxhash64(campaign_id, customer_id, contact_date, channel, response, sales_amount) AS DECIMAL(38,0)))
  FROM dwh_migration.edw_load.campaign_contact
  UNION ALL
  SELECT 'invoice', COUNT(*), CAST(SUM(total_amount) AS DECIMAL(38,4)),
         SUM(CAST(xxhash64(invoice_id, customer_id, period, issue_date, total_amount, payment_status) AS DECIMAL(38,0)))
  FROM dwh_migration.edw_load.invoice
)
SELECT m.table_name,
       m.rows AS rows_source,  d.rows AS rows_delta,
       m.control_sum AS sum_source,   d.control_sum AS sum_delta,
       CASE WHEN m.rows = d.rows AND m.control_sum <=> d.control_sum AND m.control_hash = d.control_hash
            THEN 'OK' ELSE 'KO' END AS result
FROM dwh_migration.landing.extraction_manifest m
LEFT JOIN target d ON d.table_name = m.table_name;

SELECT * FROM dwh_migration.landing.load_controls ORDER BY table_name;

-- STEP 5.4 · Parity of the converted code: open and run validation/03_reconciliation_teradata.sql
--           (10 checks: 9 OK and 1 OK (tolerance), agreed with the business BEFORE converting)

-- STEP 5.5 · Wave decision, with evidence
--   GO      = all load checks OK and 10/10 parity
--   ADJUST  = some KO with a known cause (skill rule, tolerance, source data)
--   STOP    = unexplained KO: the source is not switched off
SELECT COUNT(*)                                   AS load_checks,
       COUNT_IF(result = 'OK')                    AS ok,
       COUNT_IF(result <> 'OK')                   AS ko,
       CASE WHEN COUNT_IF(result <> 'OK') = 0 THEN 'GO (if the parity in step 5.4 is 10/10)'
            ELSE 'ADJUST / STOP: review the KO tables' END AS decision
FROM dwh_migration.landing.load_controls;

-- RESET (after the demo): empties the target to repeat the load from scratch
-- DROP SCHEMA IF EXISTS dwh_migration.edw_load CASCADE;
