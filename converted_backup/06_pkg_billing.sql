-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DWH_CORE.PKG_BILLING
-- =====================================================================
-- PKG_BILLING: monthly billing facts per customer
--   F_CALC_ARPU          -> ARPU = base revenue / active lines
--   P_LOAD_MONTHLY_FACT  -> loads FACT_MONTHLY_BILLING for one period
-- =====================================================================

-- TODO: manual review required: validate the external consumers after flattening the package's public members
-- Conversion: package function to a UC scalar function; NUMBER without precision is represented as DOUBLE and DETERMINISTIC is omitted
-- TODO: DBSQL doesn't have a type with same precision as Oracle NUMBER without arguments, check if the precision is lost.
CREATE OR REPLACE FUNCTION dwh_migration.dwh_core.pkg_billing_f_calc_arpu(
    p_base_amount DOUBLE,
    p_num_lines DOUBLE
)
RETURNS DOUBLE
RETURN CASE
    WHEN coalesce(p_num_lines, 0) = 0 THEN 0
    ELSE round(p_base_amount / p_num_lines, 2)
END;

-- Conversion: package procedure to a Unity Catalog SQL procedure with snake_case names
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.pkg_billing_p_load_monthly_fact(
    IN p_period STRING
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    DECLARE v_month_start DATE DEFAULT to_date(concat_ws('', p_period, '01'), 'yyyyMMdd');
    DECLARE v_month_end DATE DEFAULT last_day(to_date(concat_ws('', p_period, '01'), 'yyyyMMdd'));
    DECLARE v_error_message STRING;

    -- Conversion: EXCEPTION WHEN OTHERS and SQLERRM are replaced by a SQLEXCEPTION handler with diagnostics
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_error_message = MESSAGE_TEXT;
        -- Conversion: PKG_LOG.P_ERROR is logged directly to the process log table
        INSERT INTO dwh_migration.dwh_core.process_log
            (process, step, status, rows_affected, message, logged_at)
        VALUES
            ('PKG_BILLING.P_LOAD_MONTHLY_FACT', p_period, 'ERROR', NULL, v_error_message, current_timestamp());
        RESIGNAL;
    END;

    -- Conversion: PKG_LOG.P_START is logged directly to the process log table
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        ('PKG_BILLING.P_LOAD_MONTHLY_FACT', p_period, 'START', NULL, NULL, current_timestamp());

    IF v_month_start > date_trunc('MONTH', current_timestamp()) THEN
        -- Conversion: RAISE_APPLICATION_ERROR(-20001) is replaced by SIGNAL SQLSTATE 45000
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = concat_ws('', 'Future period not allowed: ', p_period);
    END IF;

    -- Conversion: dynamic TRUNCATE PARTITION is replaced by a static delete of the period
    DELETE FROM dwh_migration.dwh_core.fact_monthly_billing
    WHERE period = p_period;

    -- TODO: manual review required: BULK COLLECT has no Databricks equivalent; validate the rewrite as INSERT SELECT
    -- TODO: manual review required: FORALL has no Databricks equivalent; validate the set-based DML
    -- TODO: manual review required: the TABLE OF %ROWTYPE collection was removed when converting the flow to set-based SQL
    -- TODO: manual review required: the Oracle batch COMMITs and ROLLBACK were replaced by Databricks statement atomicity
    -- TODO: manual review required: Oracle DATE includes time; confirm that load_date is TIMESTAMP in the target table
    -- Conversion: cursor, BULK COLLECT and FORALL are consolidated into a single INSERT SELECT
    INSERT INTO dwh_migration.dwh_core.fact_monthly_billing (
        period,
        customer_id,
        segment,
        active_lines,
        base_amount,
        total_amount,
        unpaid_amount,
        arpu,
        tenure_months,
        load_date
    )
    -- Fix NESTED_AGGREGATE_FUNCTION: aggregate first in a subquery and compute ARPU outside the GROUP BY
    SELECT a.period,
           a.customer_id,
           a.segment,
           a.active_lines,
           a.base_amount,
           a.total_amount,
           a.unpaid_amount,
           dwh_migration.dwh_core.pkg_billing_f_calc_arpu(
               a.base_amount,
               a.active_lines
           ) AS arpu,
           a.tenure_months,
           a.load_date
    FROM (
    SELECT p_period AS period,
           f.customer_id,
           dc.segment,
           coalesce(ln.num_lines, 0) AS active_lines,
           sum(f.base_amount) AS base_amount,
           sum(f.total_amount) AS total_amount,
           sum(CASE WHEN f.payment_status = 'UNPAID' THEN f.total_amount ELSE 0 END) AS unpaid_amount,
           CASE
               WHEN months_between(v_month_end, dc.signup_date, false) >= 0
                   THEN floor(months_between(v_month_end, dc.signup_date, false))
               ELSE ceil(months_between(v_month_end, dc.signup_date, false))
           END AS tenure_months,
           current_timestamp() AS load_date
    FROM dwh_migration.dwh_stg.stg_invoices AS f
    INNER JOIN dwh_migration.dwh_core.dim_customer AS dc
        ON dc.customer_id = f.customer_id
       AND dc.is_current = 'Y'
    LEFT JOIN (
        SELECT l.customer_id,
               count(*) AS num_lines
        FROM dwh_migration.dwh_stg.stg_lines AS l
        WHERE l.signup_date <= v_month_end
          AND (l.disconnect_date IS NULL OR l.disconnect_date > v_month_end)
        GROUP BY l.customer_id
    ) AS ln
        ON ln.customer_id = f.customer_id
    WHERE f.period = p_period
    GROUP BY f.customer_id,
             dc.segment,
             ln.num_lines,
             dc.signup_date
    ) AS a;

    -- Conversion: PKG_LOG.P_END is logged directly to the process log table
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        ('PKG_BILLING.P_LOAD_MONTHLY_FACT', p_period, 'END', NULL, NULL, current_timestamp());
END;
