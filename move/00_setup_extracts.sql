-- =====================================================================
-- Setup of STEP 5 · MOVE (fictional company, synthetic data)
-- Simulates the data "delivery" from the source: the extracts that Teradata (TPT export) would leave in a landing zone,
-- with their control manifest (rows, control sum and hash per table).
-- The extracts are generated from dwh_migration.edw_stg (run before setup/03). Safe to re-run.
-- In a real project: Lakeflow Connect (CDC from the database), Lakehouse Federation for coexistence,
-- or bulk extracts (TPT / Data Pump / unload) + COPY INTO / Auto Loader.
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS dwh_migration.landing COMMENT 'Landing zone for the source extracts (step 5 · Move)';
CREATE VOLUME IF NOT EXISTS dwh_migration.landing.teradata_extracts COMMENT 'TPT extracts of EDW_STG (CSV with | and header)';

INSERT OVERWRITE DIRECTORY '/Volumes/dwh_migration/landing/teradata_extracts/customer_hist'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM dwh_migration.edw_stg.customer_hist;

INSERT OVERWRITE DIRECTORY '/Volumes/dwh_migration/landing/teradata_extracts/daily_usage'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM dwh_migration.edw_stg.daily_usage;

INSERT OVERWRITE DIRECTORY '/Volumes/dwh_migration/landing/teradata_extracts/campaign'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM dwh_migration.edw_stg.campaign;

INSERT OVERWRITE DIRECTORY '/Volumes/dwh_migration/landing/teradata_extracts/campaign_contact'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM dwh_migration.edw_stg.campaign_contact;

INSERT OVERWRITE DIRECTORY '/Volumes/dwh_migration/landing/teradata_extracts/invoice'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM dwh_migration.edw_stg.invoice;

-- Control manifest "from the source": computed by the extraction process before the files are sent
CREATE OR REPLACE TABLE dwh_migration.landing.extraction_manifest
COMMENT 'Control totals per table computed at the source during extraction (like the TPT control file)'
AS
SELECT 'customer_hist' AS table_name, COUNT(*) AS rows, CAST(SUM(customer_id) AS DECIMAL(38,4)) AS control_sum,
       SUM(CAST(xxhash64(customer_id, tax_id, name, segment_code, province, signup_date, load_date, load_user) AS DECIMAL(38,0))) AS control_hash
FROM dwh_migration.edw_stg.customer_hist
UNION ALL
SELECT 'daily_usage', COUNT(*), CAST(SUM(data_mb) AS DECIMAL(38,4)),
       SUM(CAST(xxhash64(customer_id, usage_date, data_mb, voice_minutes, sms_count, extra_amount) AS DECIMAL(38,0)))
FROM dwh_migration.edw_stg.daily_usage
UNION ALL
SELECT 'campaign', COUNT(*), CAST(SUM(total_cost) AS DECIMAL(38,4)),
       SUM(CAST(xxhash64(campaign_id, campaign_name, channel, start_date, end_date, total_cost) AS DECIMAL(38,0)))
FROM dwh_migration.edw_stg.campaign
UNION ALL
SELECT 'campaign_contact', COUNT(*), CAST(SUM(sales_amount) AS DECIMAL(38,4)),
       SUM(CAST(xxhash64(campaign_id, customer_id, contact_date, channel, response, sales_amount) AS DECIMAL(38,0)))
FROM dwh_migration.edw_stg.campaign_contact
UNION ALL
SELECT 'invoice', COUNT(*), CAST(SUM(total_amount) AS DECIMAL(38,4)),
       SUM(CAST(xxhash64(invoice_id, customer_id, period, issue_date, total_amount, payment_status) AS DECIMAL(38,0)))
FROM dwh_migration.edw_stg.invoice;

SELECT * FROM dwh_migration.landing.extraction_manifest ORDER BY table_name;
