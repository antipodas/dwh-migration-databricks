-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DWH_CORE.SP_LOAD_FACT_TRAFFIC
-- =====================================================================
-- SP_LOAD_FACT_TRAFFIC: aggregates the day's CDRs at line level
-- Reprocessable: deletes the day's partition before inserting.
-- =====================================================================

-- The transactional work is isolated in an atomic procedure to keep the rollback of the delete and the insert.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.sp_load_fact_traffic_worker(
    IN p_date DATE,
    OUT p_rows DECIMAL(38, 0)
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN ATOMIC
    -- The object is qualified in Unity Catalog and keeps the reprocessable delete.
    DELETE FROM dwh_migration.dwh_core.fact_daily_traffic
    WHERE traffic_date = p_date;

    -- The APPEND/PARALLEL hints are removed, the outer join is converted to an ANSI LEFT JOIN, and conditional and null expressions are normalized.
    INSERT INTO dwh_migration.dwh_core.fact_daily_traffic
        (traffic_date, line_id, customer_id, tariff_code, voice_minutes, data_mb, sms_count,
         roaming_minutes, out_of_bundle_amount, pct_data_bundle_used, load_date)
    SELECT p_date,
           l.line_id,
           l.customer_id,
           l.tariff_code,
           round(sum(CASE WHEN c.event_type = 'VOICE' THEN c.duration_sec ELSE 0 END) / 60, 2),
           round(sum(CASE WHEN c.event_type = 'DATA' THEN c.mb_consumed ELSE 0 END), 3),
           sum(CASE WHEN c.event_type = 'SMS' THEN 1 ELSE 0 END),
           round(sum(CASE WHEN c.event_type = 'ROAMING' OR c.destination_country <> 'ESP'
                          THEN coalesce(c.duration_sec, 0) ELSE 0 END) / 60, 2),
           coalesce(sum(c.amount), 0),
           -- % of the monthly data bundle consumed on the day (GB -> MB)
           CASE WHEN t.gb_included IS NOT NULL THEN
                round(100 * sum(CASE WHEN c.event_type = 'DATA' THEN c.mb_consumed ELSE 0 END) / (t.gb_included * 1024), 2)
           ELSE NULL END,
           current_timestamp()
    FROM dwh_migration.dwh_stg.stg_cdr AS c
    INNER JOIN dwh_migration.dwh_stg.stg_lines AS l
        ON c.line_id = l.line_id
    LEFT JOIN dwh_migration.dwh_stg.stg_tariffs AS t
        ON l.tariff_code = t.tariff_code
    WHERE c.start_datetime >= p_date
      AND c.start_datetime < p_date + INTERVAL 1 DAY
      AND l.status IN ('A', 'S')
    GROUP BY l.line_id, l.customer_id, l.tariff_code, t.gb_included;

    -- SQL%ROWCOUNT is converted to GET DIAGNOSTICS immediately after the INSERT.
    GET DIAGNOSTICS p_rows = ROW_COUNT;
END;

-- The public procedure is normalized to Unity Catalog, SQL procedural and invoker security.
-- TODO: manual review required: Oracle DATE includes time; p_date is mapped to DATE because it represents a processing day; verify callers do not pass a meaningful time component.
-- TODO: manual review required: the source transaction is implemented with an atomic worker and a non-atomic logging wrapper; verify callers accept this procedure boundary split.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.sp_load_fact_traffic(
    IN p_date DATE DEFAULT date_sub(current_date(), 1)
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    -- The Oracle declarations are moved to the start of the SQL block.
    DECLARE c_process STRING DEFAULT 'SP_LOAD_FACT_TRAFFIC';
    DECLARE v_date DATE DEFAULT p_date;
    DECLARE v_rows DECIMAL(38, 0);
    DECLARE v_error_message STRING;

    -- NO_DATA_FOUND is converted to a NOT FOUND handler.
    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        -- The end call is replaced by the corporate process log.
        INSERT INTO dwh_migration.dwh_core.process_log
            (process, step, status, rows_affected, message, logged_at)
        VALUES
            (c_process, date_format(v_date, 'yyyyMMdd'), 'END', 0, NULL, current_timestamp());
    END;

    -- WHEN OTHERS is converted to a SQLEXCEPTION handler with diagnostics and re-raise.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        -- SQLERRM is obtained through GET DIAGNOSTICS.
        GET DIAGNOSTICS CONDITION 1 v_error_message = MESSAGE_TEXT;
        -- The error call is replaced by the corporate process log.
        INSERT INTO dwh_migration.dwh_core.process_log
            (process, step, status, rows_affected, message, logged_at)
        VALUES
            (c_process, date_format(v_date, 'yyyyMMdd'), 'ERROR', NULL, v_error_message, current_timestamp());
        -- RAISE is converted to RESIGNAL.
        RESIGNAL;
    END;

    -- The start call is replaced by the corporate process log.
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, date_format(v_date, 'yyyyMMdd'), 'START', NULL, NULL, current_timestamp());

    -- The atomic worker keeps the transaction unit of the DELETE and the INSERT.
    CALL dwh_migration.dwh_core.sp_load_fact_traffic_worker(v_date, v_rows);

    -- The end call is replaced by the corporate process log.
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, date_format(v_date, 'yyyyMMdd'), 'END', v_rows, NULL, current_timestamp());
END;
