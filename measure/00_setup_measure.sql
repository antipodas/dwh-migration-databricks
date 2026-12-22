-- =====================================================================
-- Setup of STEP 1 · MEASURE (fictional company, synthetic data)
-- Creates:
--   * dwh_migration.source_meta                 schema with the source metadata
--   * volume source_meta.source_code            where the source/ folder is uploaded (see measure/upload_code.sh)
--   * table  source_meta.source_query_log       query log of 90 days, in the style of DBQL (Teradata)
--                                               and V$SQL/AWR (Oracle): who queries which object and how much it costs
-- In a real client this log is extracted from the source (DBC.QryLogV on Teradata, AWR/V$SQL on Oracle,
-- query_history on Snowflake...). Here it is synthetic and deterministic. Safe to re-run.
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS dwh_migration.source_meta COMMENT 'Source metadata: legacy code and query log (step 1 · Measure)';
CREATE VOLUME IF NOT EXISTS dwh_migration.source_meta.source_code COMMENT 'Copy of the legacy code (source/ folder of the kit)';

-- Usage profile per object: queries per day, distinct users, average CPU seconds and consumer.
-- Story: marketing views (Teradata) are heavily used by BI; billing (Oracle) is critical and heavily used, the bonus package (cursor) runs once a day, one view nobody uses.
-- legacy_key: original object name, kept as the hash seed so the synthetic users do not change; object_name is the English name the log and the inventory join on; one view nobody uses.
CREATE OR REPLACE TABLE dwh_migration.source_meta.synthetic_usage_profile AS
SELECT * FROM VALUES
  -- platform, object_name, queries_per_day, users, avg_cpu_sec, consumer, legacy_key
  ('TERADATA', 'EDW_MKT.V_CURRENT_CUSTOMER',            380, 140, 0.8,   'BI (Power BI)',                 'EDW_MKT.V_CLIENTE_VIGENTE'),
  ('TERADATA', 'EDW_MKT.V_KPI_CAMPAIGNS',               260,  95, 1.4,   'BI (Power BI)',                 'EDW_MKT.V_KPI_CAMPANAS'),
  ('TERADATA', 'EDW_MKT.V_TOP_CAMPAIGNS_CHANNEL',         0,   0, 0.0,   '-',                             'EDW_MKT.V_TOP_CAMPANAS_CANAL'),
  ('TERADATA', 'EDW_MKT.USAGE_MONTHLY',                 120,  40, 2.1,   'BI + analysts',                 'EDW_MKT.USO_MENSUAL'),
  ('TERADATA', 'EDW_MKT.SEGMENT_VALUE',                  90,  35, 1.2,   'Marketing analysts',           'EDW_MKT.SEGMENTO_VALOR'),
  ('TERADATA', 'EDW_MKT.RESPONSE_CAMPAIGN',              70,  25, 1.0,   'Marketing analysts',           'EDW_MKT.RESPUESTA_CAMPANA'),
  ('TERADATA', 'EDW_MKT.M_LOAD_USAGE_MONTHLY',            1,   1, 95.0,  'Monthly BTEQ chain',           'EDW_MKT.M_CARGA_USO_MENSUAL'),
  ('TERADATA', 'EDW_MKT.SP_VALUE_SEGMENTATION',           1,   1, 140.0, 'Monthly BTEQ chain',           'EDW_MKT.SP_SEGMENTACION_VALOR'),
  ('TERADATA', 'EDW_MKT.LOAD_LOG',                        6,   2, 0.1,   'Operations',                   'EDW_MKT.LOG_CARGA'),
  ('ORACLE',   'DWH_CORE.DIM_CUSTOMER',                 310, 120, 0.9,   'Billing + BI',                 'DWH_CORE.DIM_CLIENTE'),
  ('ORACLE',   'DWH_CORE.FACT_DAILY_TRAFFIC',           240,  60, 6.5,   'Billing + BI',                 'DWH_CORE.FACT_TRAFICO_DIARIO'),
  ('ORACLE',   'DWH_CORE.FACT_MONTHLY_BILLING',         220,  80, 3.2,   'Finance',                      'DWH_CORE.FACT_FACTURACION_MENSUAL'),
  ('ORACLE',   'DWH_CORE.PKG_BILLING',                   30,   2, 410.0, 'Daily chain (DBMS_SCHEDULER)', 'DWH_CORE.PKG_FACTURACION'),
  ('ORACLE',   'DWH_CORE.PKG_ORCHESTRATION',              1,   1, 30.0,  'DBMS_SCHEDULER',                'DWH_CORE.PKG_ORQUESTACION'),
  ('ORACLE',   'DWH_CORE.SP_LOAD_DIM_CUSTOMER',           1,   1, 60.0,  'Daily chain (DBMS_SCHEDULER)', 'DWH_CORE.SP_CARGA_DIM_CLIENTE'),
  ('ORACLE',   'DWH_CORE.SP_LOAD_FACT_TRAFFIC',           1,   1, 380.0, 'Daily chain (DBMS_SCHEDULER)', 'DWH_CORE.SP_CARGA_FACT_TRAFICO'),
  ('ORACLE',   'DWH_CORE.PKG_BONUS',                      1,   1, 900.0, 'Daily chain (DBMS_SCHEDULER)', 'DWH_CORE.PKG_BONOS'),
  ('ORACLE',   'DWH_CORE.V_DIM_TARIFF',                 150,  50, 0.4,   'BI',                           'DWH_CORE.V_DIM_TARIFA'),
  ('ORACLE',   'DWH_CORE.PKG_LOG',                       40,   2, 0.0,   'Operations',                   'DWH_CORE.PKG_LOG'),
  ('ORACLE',   'DWH_CORE.PROCESS_LOG',                    5,   2, 0.1,   'Operations',                   'DWH_CORE.LOG_PROCESOS'),
  ('ORACLE',   'DWH_MART.MART_ARPU_SEGMENT',            110,  45, 0.7,   'Sales management',             'DWH_MART.MART_ARPU_SEGMENTO'),
  ('ORACLE',   'DWH_MART.MART_CHURN_RISK',               85,  30, 0.9,   'Retention',                    'DWH_MART.MART_RIESGO_CHURN'),
  ('ORACLE',   'DWH_MART.V_BUSINESS_HIERARCHY',          60,  20, 2.8,   'Business',                     'DWH_MART.V_JERARQUIA_EMPRESAS'),
  ('ORACLE',   'DWH_MART.SP_MART_ARPU_SEGMENT',           1,   1, 45.0,  'Daily chain (DBMS_SCHEDULER)', 'DWH_MART.SP_MART_ARPU_SEGMENTO'),
  ('ORACLE',   'DWH_MART.SP_MART_CHURN_RISK',             1,   1, 70.0,  'Daily chain (DBMS_SCHEDULER)', 'DWH_MART.SP_MART_RIESGO_CHURN')
AS t(platform, object_name, queries_per_day, users, avg_cpu_sec, consumer, legacy_key);

-- Query log of 90 days (1 Aug to 29 Oct 2026): one row per query. ~240,000 rows.
CREATE OR REPLACE TABLE dwh_migration.source_meta.source_query_log
COMMENT 'Source query log (synthetic): equivalent to DBQL / V$SQL, 90 days'
AS
WITH days AS (SELECT explode(sequence(DATE'2026-08-01', DATE'2026-10-29')) AS query_date),
base AS (
  SELECT p.*, d.query_date,
         -- less usage on weekends for the BI
         CASE WHEN dayofweek(d.query_date) IN (1, 7) AND p.queries_per_day > 10 THEN CAST(p.queries_per_day * 0.2 AS INT)
              ELSE p.queries_per_day END AS n
  FROM dwh_migration.source_meta.synthetic_usage_profile p CROSS JOIN days d
  WHERE p.queries_per_day > 0
)
SELECT platform,
       query_date,
       object_name,
       concat('usr_', lower(platform), '_', CAST(abs(xxhash64(legacy_key, query_date, i)) % greatest(users, 1) AS STRING)) AS user_name,  -- 'usr_' is the synthetic username prefix (kept), and legacy_key (the original object name) is the hash input so the users do not change
       consumer,
       CASE WHEN object_name RLIKE '\\.(V_|MART_|DIM_|FACT_|USAGE_|SEGMENT_|RESPONSE_)' THEN 'SELECT' ELSE 'EXEC' END AS statement_type,
       CAST(avg_cpu_sec * (0.5 + (abs(xxhash64(legacy_key, query_date, i, 'cpu')) % 100) / 100.0) AS DECIMAL(12,2)) AS cpu_sec  -- 'cpu' is the CPU hash seed (already English, kept)
FROM base
LATERAL VIEW explode(sequence(1, n)) s AS i;

SELECT platform, COUNT(*) AS queries, COUNT(DISTINCT object_name) AS objects
FROM dwh_migration.source_meta.source_query_log GROUP BY platform ORDER BY platform;
