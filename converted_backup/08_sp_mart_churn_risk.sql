-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DWH_MART.SP_MART_CHURN_RISK
-- =====================================================================
-- SP_MART_CHURN_RISK: churn / porting risk score per customer
-- Signals: usage drop (30d vs prior 30d), incidents 90d,
--          porting requests, unpaid balances and tenure.
-- =====================================================================

-- Converted to a Unity Catalog SQL procedure; parameter, types, default date and declarations adapted to Databricks SQL.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_mart.sp_mart_churn_risk (
    IN p_calc_date DATE DEFAULT current_date()
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    DECLARE c_process STRING DEFAULT 'SP_MART_CHURN_RISK';
    DECLARE v_last_period STRING DEFAULT date_format(timestampadd(MONTH, -1, p_calc_date), 'yyyyMM');
    DECLARE v_rows_affected BIGINT DEFAULT 0;
    DECLARE v_error_message STRING;

    -- WHEN OTHERS converted to an EXIT HANDLER declared before the executable statements.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_error_message = MESSAGE_TEXT;
        -- TODO: manual review required: ROLLBACK has no equivalent inside the non-atomic procedure; confirm the recovery scope and the independent persistence of the error log.
        INSERT INTO dwh_migration.dwh_core.process_log
            (process, step, status, rows_affected, message, logged_at)
        VALUES
            (c_process, 'GENERAL', 'ERROR', NULL, v_error_message, current_timestamp());
        RESIGNAL;
    END;

    -- The Oracle logging package call is replaced by a write to the corporate process table.
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, date_format(p_calc_date, 'yyyyMMdd'), 'START', NULL, NULL, current_timestamp());

    -- Unnecessary dynamic SQL replaced by a native TRUNCATE with a three-part name.
    TRUNCATE TABLE dwh_migration.dwh_mart.mart_churn_risk;

    -- Unity Catalog names, date arithmetic, Oracle outer joins and months_between converted to Databricks SQL syntax.
    -- TODO: manual review required: ROWNUM = 1 picked a non-deterministic row; any_value keeps the arbitrary selection, but the ARPU tie-break rule must be confirmed.
    INSERT INTO dwh_migration.dwh_mart.mart_churn_risk
    WITH usage AS (
        SELECT f.customer_id,
               sum(CASE WHEN f.traffic_date >= dateadd(DAY, -30, p_calc_date) THEN f.data_mb + f.voice_minutes ELSE 0 END) AS usage_30d,
               sum(CASE WHEN f.traffic_date < dateadd(DAY, -30, p_calc_date) THEN f.data_mb + f.voice_minutes ELSE 0 END) AS usage_30d_prev
        FROM dwh_migration.dwh_core.fact_daily_traffic AS f
        WHERE f.traffic_date >= dateadd(DAY, -60, p_calc_date)
          AND f.traffic_date < p_calc_date
        GROUP BY f.customer_id
    ),
    porting AS (
        SELECT l.customer_id,
               count(*) AS porting_count,
               listagg(DISTINCT p.target_operator, ', ') WITHIN GROUP (ORDER BY p.target_operator) AS target_operators
        FROM dwh_migration.dwh_stg.stg_porting AS p
        INNER JOIN dwh_migration.dwh_stg.stg_lines AS l
                ON p.line_id = l.line_id
        WHERE p.request_date >=
              CASE
                  WHEN p_calc_date = last_day(p_calc_date)
                      THEN last_day(timestampadd(MONTH, -6, p_calc_date))
                  ELSE timestampadd(MONTH, -6, p_calc_date)
              END
        GROUP BY l.customer_id
    ),
    base AS (
        SELECT dc.customer_id,
               dc.segment,
               dc.province,
               -- ARPU of the last billed period (correlated scalar subquery)
               (SELECT any_value(ff.arpu)
                  FROM dwh_migration.dwh_core.fact_monthly_billing AS ff
                 WHERE ff.customer_id = dc.customer_id
                   AND ff.period = v_last_period) AS last_month_arpu,
               round(100 * (nvl(c.usage_30d, 0) - nvl(c.usage_30d_prev, 0))
                         / nullif(c.usage_30d_prev, 0), 2) AS usage_change_pct,
               (SELECT count(*)
                  FROM dwh_migration.dwh_stg.stg_incidents AS i
                 WHERE i.customer_id = dc.customer_id
                   AND i.opened_at >= dateadd(DAY, -90, p_calc_date)) AS incidents_90d,
               nvl(pt.porting_count, 0) AS porting_count,
               pt.target_operators,
               months_between(p_calc_date, dc.signup_date, false) AS tenure_months
        FROM dwh_migration.dwh_core.dim_customer AS dc
        LEFT JOIN usage AS c
               ON dc.customer_id = c.customer_id
        LEFT JOIN porting AS pt
               ON dc.customer_id = pt.customer_id
        WHERE dc.is_current = 'Y'
    ),
    scored AS (
        SELECT b.*,
               least(100,
                     greatest(0, -nvl(b.usage_change_pct, 0)) * 0.4
                   + b.incidents_90d * 8
                   + b.porting_count * 25
                   + decode(sign(b.tenure_months - 12), -1, 10, 0)) AS risk_score
        FROM base AS b
    )
    SELECT s.customer_id,
           s.segment,
           s.province,
           s.last_month_arpu,
           s.usage_change_pct,
           s.incidents_90d,
           s.porting_count,
           s.target_operators,
           round(s.risk_score, 2),
           CASE WHEN s.risk_score >= 60 THEN 'HIGH'
                WHEN s.risk_score >= 30 THEN 'MEDIUM'
                ELSE 'LOW' END,
           dense_rank() OVER (
               PARTITION BY s.province
               ORDER BY s.risk_score DESC NULLS FIRST,
                        s.last_month_arpu DESC NULLS LAST
           ),
           p_calc_date
    FROM scored AS s;

    -- Row count of the INSERT captured immediately and the Oracle logging replaced.
    GET DIAGNOSTICS v_rows_affected = ROW_COUNT;
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, 'INSERT', 'END', v_rows_affected, NULL, current_timestamp());

    -- Customers disconnected in staging must not appear in the mart
    -- Unity Catalog names converted and the Oracle MINUS operator converted to EXCEPT.
    DELETE FROM dwh_migration.dwh_mart.mart_churn_risk
    WHERE customer_id IN (
        SELECT customer_id
        FROM dwh_migration.dwh_core.dim_customer
        WHERE is_current = 'Y'
        EXCEPT
        SELECT DISTINCT customer_id
        FROM dwh_migration.dwh_stg.stg_lines
        WHERE status IN ('A', 'S')
    );

    -- Row count of the DELETE captured immediately and the Oracle logging replaced.
    GET DIAGNOSTICS v_rows_affected = ROW_COUNT;
    -- TODO: manual review required: the explicit Oracle COMMIT is removed; confirm that Databricks non-atomic/autocommit execution keeps the expected visibility and recovery.
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, 'PURGE_DISCONNECTED', 'END', v_rows_affected, NULL, current_timestamp());

-- Removed the final EXCEPTION clause, the Oracle name after END and the SQL*Plus terminator; error handling is declared at the start of the block.
END;
