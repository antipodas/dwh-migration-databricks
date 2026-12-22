-- =====================================================================
-- "reconcile-lite" validation of the code converted by Genie Migrate
-- Compares what the converted routines/views produce with an independent
-- reference calculation done directly on staging.
-- Run AFTER the chain (validation/00_run_chain.sql).
-- Each row must return result = 'OK'.
-- =====================================================================
WITH
dim AS (
  SELECT COUNT_IF(is_current = 'Y') AS current_count,
         COUNT_IF(is_current = 'Y' AND segment IN ('RESIDENTIAL', 'SME', 'ENTERPRISE')) AS decoded_count
  FROM dwh_migration.dwh_core.dim_customer
),
stg_cust AS (SELECT COUNT(*) AS n FROM dwh_migration.dwh_stg.stg_customers),
traffic_conv AS (
  SELECT SUM(voice_minutes) AS voice FROM dwh_migration.dwh_core.fact_daily_traffic
  WHERE traffic_date = DATE'2026-10-28'
),
traffic_ref AS (
  SELECT SUM(voice) AS voice FROM (
    SELECT ROUND(SUM(CASE WHEN c.event_type = 'VOICE' THEN c.duration_sec ELSE 0 END) / 60, 2) AS voice
    FROM dwh_migration.dwh_stg.stg_cdr c
    JOIN dwh_migration.dwh_stg.stg_lines l ON l.line_id = c.line_id
    WHERE c.start_datetime >= DATE'2026-10-28' AND c.start_datetime < DATE'2026-10-29'
      AND l.status IN ('A', 'S')
    GROUP BY l.line_id)
),
fact_conv AS (
  SELECT period, SUM(total_amount) AS total FROM dwh_migration.dwh_core.fact_monthly_billing GROUP BY period
),
fact_ref AS (
  SELECT period, SUM(total_amount) AS total FROM dwh_migration.dwh_stg.stg_invoices GROUP BY period
),
hier AS (
  SELECT COUNT(*) AS nodes, COUNT_IF(level = 1) AS roots, MAX(level) AS levels
  FROM dwh_migration.dwh_mart.v_business_hierarchy
),
sites AS (SELECT customer_id FROM dwh_migration.dwh_mart.v_business_hierarchy WHERE level > 2),
arpu_conv AS (
  SELECT total_revenue AS total FROM dwh_migration.dwh_mart.mart_arpu_segment
  WHERE period = '202609' AND segment = 'TOTAL' AND province = 'TOTAL'
),
arpu_ref AS (
  SELECT SUM(f.total_amount) AS total
  FROM dwh_migration.dwh_core.fact_monthly_billing f
  LEFT ANTI JOIN sites s ON s.customer_id = f.customer_id
  WHERE f.period = '202609'
),
active AS (
  SELECT DISTINCT customer_id FROM dwh_migration.dwh_stg.stg_lines WHERE status IN ('A', 'S')
),
churn_disconnected AS (
  SELECT COUNT(*) AS n FROM dwh_migration.dwh_mart.mart_churn_risk m
  LEFT ANTI JOIN active a ON a.customer_id = m.customer_id
),
churn_signal AS (
  SELECT ROUND(100 * AVG(CASE WHEN customer_id % 12 = 0 AND risk_level = 'HIGH' THEN 1
                              WHEN customer_id % 12 = 0 THEN 0 END), 1) AS pct_high_signal,
         ROUND(100 * AVG(CASE WHEN customer_id % 12 <> 0 AND risk_level = 'HIGH' THEN 1
                              WHEN customer_id % 12 <> 0 THEN 0 END), 1) AS pct_high_rest
  FROM dwh_migration.dwh_mart.mart_churn_risk
)
SELECT '1. dim_customer: current versions = staging customers' AS control,
       CAST(d.current_count AS STRING) AS converted, CAST(s.n AS STRING) AS reference,
       IF(d.current_count = s.n, 'OK', 'KO') AS result
FROM dim d CROSS JOIN stg_cust s
UNION ALL
SELECT '2. dim_customer: segments RES/SME/ENT decoded',
       CAST(d.decoded_count AS STRING), CAST(s.n AS STRING), IF(d.decoded_count = s.n, 'OK', 'KO')
FROM dim d CROSS JOIN stg_cust s
UNION ALL
SELECT '3. fact_daily_traffic 28 Oct: voice minutes vs CDR',
       CAST(c.voice AS STRING), CAST(r.voice AS STRING), IF(abs(c.voice - r.voice) < 0.01, 'OK', 'KO')
FROM traffic_conv c CROSS JOIN traffic_ref r
UNION ALL
SELECT concat('4. fact_monthly_billing ', r.period, ': total_amount vs invoices'),
       CAST(c.total AS STRING), CAST(r.total AS STRING), IF(c.total = r.total, 'OK', 'KO')
FROM fact_ref r LEFT JOIN fact_conv c USING (period)
UNION ALL
SELECT '5. v_business_hierarchy (CONNECT BY): nodes / roots / levels',
       concat(j.nodes, ' / ', j.roots, ' / ', j.levels), '450 / 60 / 3',
       IF(j.nodes = 450 AND j.roots = 60 AND j.levels = 3, 'OK', 'KO')
FROM hier j
UNION ALL
SELECT '6. mart_arpu_segment 202609: TOTAL/TOTAL row vs billing (without level 3 sites)',
       CAST(c.total AS STRING), CAST(r.total AS STRING), IF(c.total = r.total, 'OK', 'KO')
FROM arpu_conv c CROSS JOIN arpu_ref r
UNION ALL
SELECT '7. mart_churn_risk: no disconnected customers',
       CAST(b.n AS STRING), '0', IF(b.n = 0, 'OK', 'KO')
FROM churn_disconnected b
UNION ALL
SELECT '8. mart_churn_risk: % HIGH in customers with synthetic signal > rest',
       CAST(c.pct_high_signal AS STRING), CAST(c.pct_high_rest AS STRING),
       IF(c.pct_high_signal > c.pct_high_rest, 'OK', 'KO')
FROM churn_signal c;
