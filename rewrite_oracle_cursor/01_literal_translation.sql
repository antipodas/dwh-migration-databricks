-- (A) LITERAL TRANSLATION: what comes out if the cursor is "translated" as is (FOR ... DO row by row).
-- Compiles and gives the right result... but each iteration runs 3 SELECT + 1 MERGE against Delta.
-- p_max_customers only exists so the demo can measure it without waiting hours.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus_literal(IN p_period STRING, IN p_max_customers INT)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
  DECLARE v_month_end DATE DEFAULT last_day(to_date(p_period || '01', 'yyyyMMdd'));
  DECLARE v_months INT; DECLARE v_billed DECIMAL(12,2); DECLARE v_incidents INT; DECLARE v_porting INT;
  DECLARE v_bonus DECIMAL(8,2); DECLARE v_reason STRING;
  FOR r AS (SELECT customer_id, signup_date FROM dwh_migration.dwh_core.dim_customer
            WHERE is_current = 'Y' AND segment IN ('RESIDENTIAL', 'SME')
            ORDER BY customer_id LIMIT p_max_customers) DO
    SET v_months = CAST(floor(months_between(v_month_end, r.signup_date)) AS INT);
    SET v_billed = (SELECT coalesce(SUM(total_amount), 0) FROM dwh_migration.dwh_stg.stg_invoices
                  WHERE customer_id = r.customer_id AND period = p_period);
    SET v_incidents = (SELECT COUNT(*) FROM dwh_migration.dwh_stg.stg_incidents
                 WHERE customer_id = r.customer_id AND opened_at >= date_sub(v_month_end, 90));
    SET v_porting = (SELECT COUNT(*) FROM dwh_migration.dwh_stg.stg_porting p
                   JOIN dwh_migration.dwh_stg.stg_lines l ON p.line_id = l.line_id
                   WHERE l.customer_id = r.customer_id AND p.status = 'REQUESTED');
    IF v_porting > 0 THEN SET v_bonus = 20; SET v_reason = 'RETENTION_PORTABILITY';
    ELSEIF v_months >= 60 AND v_incidents >= 3 THEN SET v_bonus = least(round(v_billed * 0.10, 2), 15); SET v_reason = 'INCIDENT_COMPENSATION';
    ELSEIF v_months >= 120 THEN SET v_bonus = 5; SET v_reason = 'LOYALTY_10_YEARS';
    ELSE SET v_bonus = 0;
    END IF;
    IF v_bonus > 0 THEN
      MERGE INTO dwh_migration.dwh_core.loyalty_bonus_literal t
      USING (SELECT p_period AS period, r.customer_id AS customer_id) s
        ON t.period = s.period AND t.customer_id = s.customer_id
      WHEN MATCHED THEN UPDATE SET bonus_eur = v_bonus, reason = v_reason, calc_date = current_timestamp()
      WHEN NOT MATCHED THEN INSERT (period, customer_id, bonus_eur, reason, calc_date)
        VALUES (p_period, r.customer_id, v_bonus, v_reason, current_timestamp());
    END IF;
  END FOR;
END;
