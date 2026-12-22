-- Conversion reference (Teradata EDW_MKT -> Databricks SQL / Unity Catalog)
-- FALLBACK/JOURNAL/MERGEBLOCKRATIO/COMPRESS: no equivalent (Delta already replicates and compresses).
-- PRIMARY INDEX + PARTITION BY RANGE_N -> CLUSTER BY (liquid clustering). COLLECT STATISTICS -> Predictive Optimization.
-- SET TABLE (no duplicates) -> informational PRIMARY KEY + MERGE in the load.
CREATE TABLE IF NOT EXISTS dwh_migration.edw_mkt.usage_monthly (
  period STRING NOT NULL,
  period_date DATE NOT NULL,
  customer_id INT NOT NULL,
  segment STRING,
  days_with_usage SMALLINT,
  data_gb DECIMAL(12,3),
  voice_minutes DECIMAL(12,2),
  sms_count INT,
  extra_amount DECIMAL(12,2),
  flag_heavy_user TINYINT,
  process_ts TIMESTAMP DEFAULT current_timestamp())
CLUSTER BY (period_date, customer_id)
TBLPROPERTIES ('delta.feature.allowColumnDefaults' = 'supported');

CREATE TABLE IF NOT EXISTS dwh_migration.edw_mkt.response_campaign (
  campaign_id INT NOT NULL,
  customer_id INT NOT NULL,
  channel STRING,
  contact_date DATE,
  response_flag STRING,
  sales_amount DECIMAL(10,2),
  updated_date DATE,
  CONSTRAINT pk_response_campaign PRIMARY KEY (campaign_id, customer_id))
CLUSTER BY (campaign_id);

CREATE TABLE IF NOT EXISTS dwh_migration.edw_mkt.segment_value (
  period STRING NOT NULL,
  customer_id INT NOT NULL,
  segment STRING,
  province STRING,
  billing_amount DECIMAL(12,2),
  value_decile TINYINT,
  value_tier STRING)
CLUSTER BY (period, customer_id);

CREATE TABLE IF NOT EXISTS dwh_migration.edw_mkt.load_log (
  process STRING,
  period STRING,
  status STRING,
  rows INT,
  message STRING,
  log_ts TIMESTAMP DEFAULT current_timestamp())
TBLPROPERTIES ('delta.feature.allowColumnDefaults' = 'supported');
