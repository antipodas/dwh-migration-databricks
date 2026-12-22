-- (B) SET-BASED REWRITE: the same business rule expressed as sets. A single MERGE.
-- This is what to ask for (in the skill and in review) for any row-by-row cursor.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus(IN p_period STRING)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
  DECLARE v_month_end DATE DEFAULT last_day(to_date(p_period || '01', 'yyyyMMdd'));
  MERGE INTO dwh_migration.dwh_core.loyalty_bonus t
  USING (
    WITH cust AS (
      SELECT customer_id, CAST(floor(months_between(v_month_end, signup_date)) AS INT) AS tenure_months
      FROM dwh_migration.dwh_core.dim_customer
      WHERE is_current = 'Y' AND segment IN ('RESIDENTIAL', 'SME')),
    fac AS (SELECT customer_id, SUM(total_amount) AS fact FROM dwh_migration.dwh_stg.stg_invoices
            WHERE period = p_period GROUP BY customer_id),
    inc AS (SELECT customer_id, COUNT(*) AS n FROM dwh_migration.dwh_stg.stg_incidents
            WHERE opened_at >= date_sub(v_month_end, 90) GROUP BY customer_id),
    port AS (SELECT DISTINCT l.customer_id FROM dwh_migration.dwh_stg.stg_porting p
            JOIN dwh_migration.dwh_stg.stg_lines l ON p.line_id = l.line_id WHERE p.status = 'REQUESTED'),
    rules AS (
      SELECT c.customer_id,
             CASE WHEN port.customer_id IS NOT NULL THEN 20
                  WHEN c.tenure_months >= 60 AND coalesce(inc.n, 0) >= 3 THEN least(round(coalesce(fac.fact, 0) * 0.10, 2), 15)
                  WHEN c.tenure_months >= 120 THEN 5 ELSE 0 END AS bonus_eur,
             CASE WHEN port.customer_id IS NOT NULL THEN 'RETENTION_PORTABILITY'
                  WHEN c.tenure_months >= 60 AND coalesce(inc.n, 0) >= 3 THEN 'INCIDENT_COMPENSATION'
                  WHEN c.tenure_months >= 120 THEN 'LOYALTY_10_YEARS' END AS reason
      FROM cust c LEFT JOIN fac ON fac.customer_id = c.customer_id
      LEFT JOIN inc ON inc.customer_id = c.customer_id
      LEFT JOIN port ON port.customer_id = c.customer_id)
    SELECT p_period AS period, customer_id, bonus_eur, reason FROM rules WHERE bonus_eur > 0
  ) s
  ON t.period = s.period AND t.customer_id = s.customer_id
  WHEN MATCHED THEN UPDATE SET bonus_eur = s.bonus_eur, reason = s.reason, calc_date = current_timestamp()
  WHEN NOT MATCHED THEN INSERT (period, customer_id, bonus_eur, reason, calc_date)
    VALUES (s.period, s.customer_id, s.bonus_eur, s.reason, current_timestamp());
END;
