-- =====================================================================
-- Genie Migrate demo setup (fictional company): synthetic staging data
-- Represents the data ALREADY migrated from Oracle (DWH_STG) to Unity Catalog.
-- Everything is fictional and deterministic (hash-based), safe to re-run.
-- Demo reference date: 2026-10-29
-- =====================================================================

CREATE CATALOG IF NOT EXISTS dwh_migration COMMENT 'Genie Migrate demo: Oracle billing DWH -> Databricks (synthetic data)';
CREATE SCHEMA IF NOT EXISTS dwh_migration.dwh_stg  COMMENT 'Staging: replica of DWH_STG (Oracle), already migrated';
CREATE SCHEMA IF NOT EXISTS dwh_migration.dwh_core COMMENT 'Core layer: target of the converted code (DWH_CORE)';
CREATE SCHEMA IF NOT EXISTS dwh_migration.dwh_mart COMMENT 'Mart layer: target of the converted code (DWH_MART)';

-- ---------------------------------------------------------------- TARIFFS
CREATE OR REPLACE TABLE dwh_migration.dwh_stg.stg_tariffs (
  tariff_code STRING, tariff_desc STRING, family STRING, monthly_fee DECIMAL(8,2),
  gb_included INT, min_included INT, commercial_start_date DATE, commercial_end_date DATE)
COMMENT 'Tariff catalog (Oracle DWH_STG.STG_TARIFFS)';

INSERT INTO dwh_migration.dwh_stg.stg_tariffs VALUES
  ('MOB05',  'mobile contract 5gb',          'Mobile',      12.00,   5,  999, DATE'2019-01-01', NULL),
  ('MOB30',  'mobile contract 30gb',         'Mobile',      20.00,  30,  999, DATE'2020-03-01', NULL),
  ('MOBUNL', 'mobile contract unlimited',    'Mobile',      35.00, 999,  999, DATE'2021-06-01', NULL),
  ('PCK1',   'fiber 1gb + mobile pack','Pack', 70.00,  50,  999, DATE'2023-05-01', NULL),
  ('PCK2',   'total pack',            'Pack',115.00, 999,  999, DATE'2023-05-01', NULL),
  ('FUS0',   'fusion zero',                 'Fusion',     62.00,  25,  999, DATE'2018-01-01', DATE'2023-04-30'),
  ('FUS+',   'fusion plus',                 'Fusion',     95.00, 999,  999, DATE'2018-01-01', DATE'2023-04-30'),
  ('FIB600', 'fiber only 600mb',            'Fiber',      35.00, NULL, NULL, DATE'2020-01-01', NULL),
  ('BIZ10',  'business mobile 10gb',         'Business',   15.00,  10,  999, DATE'2019-01-01', NULL),
  ('BIZ50',  'business mobile 50gb',         'Business',   25.00,  50,  999, DATE'2021-01-01', NULL),
  ('BIZUNL', 'business mobile unlimited',    'Business',   39.00, 999,  999, DATE'2022-01-01', NULL),
  ('PREP',   'prepaid card',             'Mobile',       9.00,   3,  100, DATE'2015-01-01', DATE'2021-12-31');

-- ---------------------------------------------------------------- CUSTOMERS
-- 1-60 business groups (root), 61-300 subsidiaries (level 2), 301-450 sites (level 3),
-- 451-5000 residential (80%) / SME (20%)
CREATE OR REPLACE TABLE dwh_migration.dwh_stg.stg_customers
COMMENT 'Customers (Oracle DWH_STG.STG_CUSTOMERS). SEGMENT is coded RES/SME/ENT'
AS
WITH base AS (
  SELECT CAST(id AS INT) AS customer_id, abs(xxhash64(id, 'cli')) AS h  -- 'cli' is a hash seed kept from the original Spanish script: changing it would change the generated customers
  FROM range(1, 5001)
),
prov AS (
  SELECT posexplode(array('Madrid','Madrid','Madrid','Barcelona','Barcelona','Valencia','Sevilla','Malaga',
                          'Bizkaia','Zaragoza','A Coruna','Asturias','Murcia','Alicante','Las Palmas','Valladolid')) AS (pos, province)
)
SELECT
  b.customer_id,
  concat(CASE WHEN b.customer_id <= 450 THEN 'B' ELSE '' END,  -- 'B' (company tax IDs) and the check-letter string below are the official Spanish tax-ID format and algorithm, kept as is
         lpad(CAST(b.h % 100000000 AS STRING), 8, '0'),
         CASE WHEN b.customer_id <= 450 THEN '' ELSE substr('TRWAGMYFPDXBNJZSQVHLCKE', CAST(b.h % 23 AS INT) + 1, 1) END) AS tax_id,
  CASE
    WHEN b.customer_id <= 60  THEN concat('Group ', element_at(array('Iberica','Atlantico','Levante','Cantabrico','Meseta','Mediterraneo'), CAST(b.h % 6 AS INT) + 1), ' ', b.customer_id, ' SA')
    WHEN b.customer_id <= 300 THEN concat('Subsidiary ', b.customer_id, ' SL')
    WHEN b.customer_id <= 450 THEN concat('Site ', b.customer_id)
    ELSE concat(element_at(array('Lucia','Hugo','Martina','Mateo','Sofia','Leo','Paula','Daniel','Carmen','Javier'), CAST(b.h % 10 AS INT) + 1), ' ',
                element_at(array('Garcia','Rodriguez','Gonzalez','Fernandez','Lopez','Martinez','Sanchez','Perez','Gomez','Martin'), CAST((b.h DIV 10) % 10 AS INT) + 1))
  END AS name,
  CASE WHEN b.customer_id <= 450 THEN 'ENT'
       WHEN b.h % 5 = 0 THEN 'SME'
       ELSE 'RES' END AS segment,
  p.province,
  CASE WHEN b.customer_id BETWEEN 61  AND 300 THEN CAST(1  + (b.h % 60)  AS INT)
       WHEN b.customer_id BETWEEN 301 AND 450 THEN CAST(61 + (b.h % 240) AS INT)
       ELSE NULL END AS parent_customer_id,
  date_add(DATE'2005-01-01', CAST(b.h % 7900 AS INT)) AS signup_date,
  DATE'2026-10-29' AS load_date
FROM base b
JOIN prov p ON p.pos = b.h % 16;

-- ---------------------------------------------------------------- LINES
CREATE OR REPLACE TABLE dwh_migration.dwh_stg.tmp_lines AS
WITH l AS (
  SELECT CAST(id AS BIGINT) AS line_id, abs(xxhash64(id, 'lin')) AS h  -- 'lin' is a hash seed kept from the original Spanish script: changing it would change the generated lines
  FROM range(1, 11001)
),
lc AS (
  -- business customers have more lines
  SELECT l.*, CASE WHEN l.h % 4 = 0 THEN CAST(1 + (l.h DIV 4) % 450 AS INT)
                   ELSE CAST(451 + (l.h DIV 4) % 4550 AS INT) END AS customer_id
  FROM l
)
SELECT
  lc.line_id,
  lc.customer_id,
  concat('6', lpad(CAST(lc.h % 100000000 AS STRING), 8, '0')) AS msisdn,
  CASE WHEN c.segment = 'ENT' THEN element_at(array('BIZ10','BIZ50','BIZUNL'), CAST(lc.h % 3 AS INT) + 1)
       ELSE element_at(array('MOB05','MOB30','MOBUNL','PCK1','PCK2','FUS0','FUS+','FIB600','PREP','MOB30'), CAST(lc.h % 10 AS INT) + 1) END AS tariff_code,
  CASE WHEN c.segment <> 'ENT' AND lc.h % 10 = 7 THEN 'FIBER' ELSE 'MOBILE' END AS line_type,
  greatest(c.signup_date, date_add(c.signup_date, CAST(lc.h % 1500 AS INT))) AS signup_date_raw,
  CASE WHEN lc.h % 100 < 90 THEN 'A' WHEN lc.h % 100 < 94 THEN 'S' ELSE 'D' END AS status
FROM lc JOIN dwh_migration.dwh_stg.stg_customers c USING (customer_id);

CREATE OR REPLACE TABLE dwh_migration.dwh_stg.stg_lines
COMMENT 'Mobile/fixed lines (Oracle DWH_STG.STG_LINES). STATUS A=active, S=suspended, D=disconnected'
AS
SELECT line_id, customer_id, msisdn, tariff_code, line_type,
       least(signup_date_raw, DATE'2026-07-01') AS signup_date,
       CASE WHEN status = 'D' THEN date_add(DATE'2026-05-01', CAST(line_id % 170 AS INT)) END AS disconnect_date,
       status
FROM dwh_migration.dwh_stg.tmp_lines;

DROP TABLE IF EXISTS dwh_migration.dwh_stg.tmp_lines;

-- ---------------------------------------------------------------- CDR (60 days)
-- Customers "at risk" (customer_id % 12 = 0) reduce usage in the last 30 days.
CREATE OR REPLACE TABLE dwh_migration.dwh_stg.stg_cdr
COMMENT 'Call Detail Records 30 Aug to 28 Oct 2026 (Oracle DWH_STG.STG_CDR)'
AS
WITH days AS (
  SELECT explode(sequence(DATE'2026-08-30', DATE'2026-10-28', INTERVAL 1 DAY)) AS day
),
ld AS (
  SELECT l.line_id, l.customer_id, d.day,
         abs(xxhash64(l.line_id, d.day)) AS h,
         CASE WHEN l.customer_id % 12 = 0 AND d.day >= DATE'2026-09-29' THEN 1 ELSE 3 END AS max_events
  FROM dwh_migration.dwh_stg.stg_lines l CROSS JOIN days d
  WHERE l.status IN ('A', 'S')
),
ev AS (
  SELECT ld.*, k, abs(xxhash64(ld.h, k)) AS hk
  FROM ld LATERAL VIEW explode(sequence(1, CAST(1 + ld.h % ld.max_events AS INT))) e AS k
)
SELECT
  line_id * 100000 + datediff(day, DATE'2026-01-01') * 10 + k AS cdr_id,
  line_id,
  to_timestamp(day) + make_interval(0, 0, 0, 0, CAST(hk % 24 AS INT), CAST((hk DIV 24) % 60 AS INT), 0) AS start_datetime,
  CASE WHEN hk % 100 < 50 THEN 'DATA' WHEN hk % 100 < 82 THEN 'VOICE' WHEN hk % 100 < 96 THEN 'SMS' ELSE 'ROAMING' END AS event_type,
  CASE WHEN hk % 100 BETWEEN 50 AND 81 OR hk % 100 >= 96 THEN CAST(10 + hk % 900 AS INT) ELSE 0 END AS duration_sec,
  CASE WHEN hk % 100 < 50 THEN CAST((hk % 80000) / 100.0 AS DECIMAL(12,3)) ELSE 0 END AS mb_consumed,
  CASE WHEN hk % 100 >= 96 THEN element_at(array('FRA','PRT','GBR','USA','MAR'), CAST(hk % 5 AS INT) + 1) ELSE 'ESP' END AS destination_country,
  CASE WHEN hk % 100 >= 96 THEN CAST((hk % 500) / 100.0 AS DECIMAL(10,4))
       WHEN hk % 100 BETWEEN 82 AND 95 THEN CAST(0.12 AS DECIMAL(10,4))
       ELSE CAST(0 AS DECIMAL(10,4)) END AS amount
FROM ev;

-- ---------------------------------------------------------------- INVOICES (Jul-Sep 2026)
CREATE OR REPLACE TABLE dwh_migration.dwh_stg.stg_invoices
COMMENT 'Monthly invoices per customer (Oracle DWH_STG.STG_INVOICES). PERIOD = YYYYMM'
AS
WITH per AS (
  SELECT explode(array('202607','202608','202609')) AS period
),
fees AS (
  SELECT l.customer_id, SUM(t.monthly_fee) AS fee
  FROM dwh_migration.dwh_stg.stg_lines l
  JOIN dwh_migration.dwh_stg.stg_tariffs t USING (tariff_code)
  GROUP BY l.customer_id
)
SELECT
  CAST(c.customer_id AS BIGINT) * 1000 + CAST(substr(p.period, 5, 2) AS INT) AS invoice_id,
  c.customer_id,
  p.period,
  date_add(to_date(concat(p.period, '01'), 'yyyyMMdd'), 33) AS issue_date,
  CAST(c.fee * (0.92 + (abs(xxhash64(c.customer_id, p.period)) % 17) / 100.0) AS DECIMAL(12,2)) AS base_amount,
  CAST(c.fee * (0.92 + (abs(xxhash64(c.customer_id, p.period)) % 17) / 100.0) * 0.21 AS DECIMAL(12,2)) AS tax_amount,
  CAST(c.fee * (0.92 + (abs(xxhash64(c.customer_id, p.period)) % 17) / 100.0) * 1.21 AS DECIMAL(12,2)) AS total_amount,
  CASE WHEN c.customer_id % 12 = 0 AND p.period >= '202608' AND abs(xxhash64(c.customer_id)) % 3 = 0 THEN 'UNPAID'
       WHEN abs(xxhash64(c.customer_id, p.period, 'pago')) % 100 < 3 THEN 'UNPAID'  -- 'pago' is a hash seed kept from the original Spanish script: changing it would change the generated payment statuses
       WHEN abs(xxhash64(c.customer_id, p.period, 'pago')) % 100 < 8 THEN 'PENDING'
       ELSE 'PAID' END AS payment_status
FROM fees c CROSS JOIN per p;

-- ---------------------------------------------------------------- PORTING
CREATE OR REPLACE TABLE dwh_migration.dwh_stg.stg_porting
COMMENT 'Outbound number porting requests (Oracle DWH_STG.STG_PORTING)'
AS
SELECT
  CAST(line_id AS BIGINT) + 900000000 AS request_id,  -- 'op', 'fs', 'st' and 'p' are hash seeds kept from the original Spanish script: changing them would change the generated porting data
  line_id,
  element_at(array('Nordtel','Brisa Mobile','Kite','Lumo','Aurora Telecom'), CAST(abs(xxhash64(line_id, 'op')) % 5 AS INT) + 1) AS target_operator,
  date_add(DATE'2026-05-01', CAST(abs(xxhash64(line_id, 'fs')) % 180 AS INT)) AS request_date,
  element_at(array('REQUESTED','RETAINED','EXECUTED'), CAST(abs(xxhash64(line_id, 'st')) % 3 AS INT) + 1) AS status
FROM dwh_migration.dwh_stg.stg_lines
WHERE (customer_id % 12 = 0 AND abs(xxhash64(line_id, 'p')) % 3 = 0)
   OR abs(xxhash64(line_id, 'p')) % 100 = 0;

-- ---------------------------------------------------------------- INCIDENTS
CREATE OR REPLACE TABLE dwh_migration.dwh_stg.stg_incidents
COMMENT 'Customer incidents / claims (Oracle DWH_STG.STG_INCIDENTS)'
AS
WITH i AS (SELECT id, abs(xxhash64(id, 'inc')) AS h FROM range(1, 7001))  -- 'inc' is a hash seed kept from the original Spanish script: changing it would change the generated incidents
SELECT
  CAST(id AS BIGINT) AS incident_id,
  CAST(CASE WHEN h % 3 = 0 THEN 12 * (1 + (h DIV 3) % 416) ELSE 1 + (h DIV 3) % 5000 END AS INT) AS customer_id,
  to_timestamp(date_add(DATE'2026-04-01', CAST(h % 210 AS INT))) + make_interval(0,0,0,0, CAST(h % 13 AS INT) + 8, 0, 0) AS opened_at,
  element_at(array('COVERAGE','BILLING','FIBER_FAULT','CUSTOMER_CARE','PORTABILITY'), CAST(h % 5 AS INT) + 1) AS category,
  CASE WHEN h % 10 < 8 THEN to_timestamp(date_add(DATE'2026-04-01', CAST(h % 210 AS INT) + CAST(h % 7 AS INT))) END AS closed_at
FROM i;

-- ---------------------------------------------------------------- SUMMARY
SELECT 'stg_customers' AS table_name, COUNT(*) AS rows FROM dwh_migration.dwh_stg.stg_customers
UNION ALL SELECT 'stg_lines', COUNT(*) FROM dwh_migration.dwh_stg.stg_lines
UNION ALL SELECT 'stg_tariffs', COUNT(*) FROM dwh_migration.dwh_stg.stg_tariffs
UNION ALL SELECT 'stg_cdr', COUNT(*) FROM dwh_migration.dwh_stg.stg_cdr
UNION ALL SELECT 'stg_invoices', COUNT(*) FROM dwh_migration.dwh_stg.stg_invoices
UNION ALL SELECT 'stg_porting', COUNT(*) FROM dwh_migration.dwh_stg.stg_porting
UNION ALL SELECT 'stg_incidents', COUNT(*) FROM dwh_migration.dwh_stg.stg_incidents;
