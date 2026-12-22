-- =====================================================================
-- Genie Migrate demo setup (fictional company) - Marketing EDW on Teradata
-- "Already migrated" staging (EDW_STG) read by the demo Teradata scripts.
-- Derived from dwh_migration.dwh_stg (run before setup/01). Deterministic and safe to re-run.
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS dwh_migration.edw_stg COMMENT 'Teradata staging (EDW_STG), already migrated';
CREATE SCHEMA IF NOT EXISTS dwh_migration.edw_mkt COMMENT 'Target of the converted Teradata code (EDW_MKT)';

-- Customer history (SCD type "append"): 1 version per customer + a 2nd version for 1 in 7
CREATE OR REPLACE TABLE dwh_migration.edw_stg.customer_hist
COMMENT 'EDW_STG.CUSTOMER_HIST (Teradata): one row per customer version'
AS
SELECT customer_id, tax_id, name, segment AS segment_code, province, signup_date,
       DATE'2026-06-30' AS load_date, 'ETL_INITIAL' AS load_user
FROM dwh_migration.dwh_stg.stg_customers
UNION ALL
SELECT customer_id, tax_id, upper(name) AS name,
       CASE WHEN segment = 'RES' AND customer_id % 2 = 0 THEN 'SME' ELSE segment END AS segment_code,
       CASE WHEN customer_id % 3 = 0 THEN 'Madrid' ELSE province END AS province,
       signup_date, DATE'2026-10-15' AS load_date, 'ETL_DAILY' AS load_user
FROM dwh_migration.dwh_stg.stg_customers
WHERE customer_id % 7 = 0;

-- Daily usage per customer (aggregated from CDRs)
CREATE OR REPLACE TABLE dwh_migration.edw_stg.daily_usage
COMMENT 'EDW_STG.DAILY_USAGE (Teradata): daily usage per customer'
AS
SELECT l.customer_id,
       CAST(c.start_datetime AS DATE)                                                 AS usage_date,
       CAST(SUM(c.mb_consumed) AS DECIMAL(15,3))                                     AS data_mb,
       CAST(SUM(CASE WHEN c.event_type IN ('VOICE','ROAMING') THEN c.duration_sec ELSE 0 END) / 60.0 AS DECIMAL(12,2)) AS voice_minutes,
       CAST(SUM(CASE WHEN c.event_type = 'SMS' THEN 1 ELSE 0 END) AS INT)            AS sms_count,
       CAST(SUM(c.amount) AS DECIMAL(12,4))                                          AS extra_amount
FROM dwh_migration.dwh_stg.stg_cdr c
JOIN dwh_migration.dwh_stg.stg_lines l ON l.line_id = c.line_id
GROUP BY ALL;

-- Marketing campaigns
CREATE OR REPLACE TABLE dwh_migration.edw_stg.campaign (
  campaign_id INT, campaign_name STRING, channel STRING, start_date DATE, end_date DATE, total_cost DECIMAL(12,2))
COMMENT 'EDW_STG.CAMPAIGN (Teradata)';
INSERT INTO dwh_migration.edw_stg.campaign VALUES
  (101, 'Fiber 1Gb summer',        'EMAIL',   DATE'2026-07-01', DATE'2026-08-31', 18000.00),
  (102, 'Mobile porting',          'TELEMKT', DATE'2026-07-15', DATE'2026-09-15', 42000.00),
  (103, 'Pack total upsell',    'APP',     DATE'2026-08-01', DATE'2026-09-30',  9500.00),
  (104, 'Roaming holidays',        'SMS',     DATE'2026-07-01', DATE'2026-08-31',  3200.00),
  (105, 'Business 50Gb',           'TELEMKT', DATE'2026-09-01', DATE'2026-10-31', 27500.00),
  (106, 'Retention high risk',     'TELEMKT', DATE'2026-09-15', DATE'2026-10-31', 31000.00),
  (107, 'Back to school data',     'EMAIL',   DATE'2026-09-01', DATE'2026-09-30',  7800.00),
  (108, 'TV + fiber autumn',       'APP',     DATE'2026-10-01', DATE'2026-11-30', 12400.00);

-- Campaign contacts: ~40% of non-business customers, with response and sale
CREATE OR REPLACE TABLE dwh_migration.edw_stg.campaign_contact
COMMENT 'EDW_STG.CAMPAIGN_CONTACT (Teradata): one contact per customer and campaign'
AS
WITH base AS (
  SELECT c.customer_id, abs(xxhash64(c.customer_id, 'cmp')) AS h  -- 'cmp' is a hash seed kept from the original Spanish script: changing it would change the generated campaign contacts
  FROM dwh_migration.dwh_stg.stg_customers c
  WHERE c.customer_id > 450
),
assigned AS (
  SELECT customer_id, h, 101 + CAST(h % 8 AS INT) AS campaign_id FROM base WHERE h % 5 < 2
)
SELECT a.campaign_id, a.customer_id,
       date_add(k.start_date, CAST((a.h DIV 8) % 25 AS INT)) AS contact_date,
       k.channel,
       CASE WHEN (a.h DIV 100) % 100 < 12 THEN 'Y'
            WHEN (a.h DIV 100) % 100 < 20 THEN NULL
            ELSE 'N' END AS response,
       CASE WHEN (a.h DIV 100) % 100 < 12 THEN CAST(20 + (a.h % 9000) / 100.0 AS DECIMAL(10,2)) ELSE NULL END AS sales_amount
FROM assigned a JOIN dwh_migration.edw_stg.campaign k ON k.campaign_id = a.campaign_id;

-- Invoices (copy of the Oracle replica, as the Teradata EDW holds it)
CREATE OR REPLACE TABLE dwh_migration.edw_stg.invoice
COMMENT 'EDW_STG.INVOICE (Teradata): monthly invoices per customer'
AS SELECT invoice_id, customer_id, period, issue_date, total_amount, payment_status
FROM dwh_migration.dwh_stg.stg_invoices;

SELECT 'customer_hist' AS table_name, COUNT(*) AS rows FROM dwh_migration.edw_stg.customer_hist
UNION ALL SELECT 'daily_usage', COUNT(*) FROM dwh_migration.edw_stg.daily_usage
UNION ALL SELECT 'campaign', COUNT(*) FROM dwh_migration.edw_stg.campaign
UNION ALL SELECT 'campaign_contact', COUNT(*) FROM dwh_migration.edw_stg.campaign_contact
UNION ALL SELECT 'invoice', COUNT(*) FROM dwh_migration.edw_stg.invoice;
