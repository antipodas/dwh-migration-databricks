-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DWH_MART.SP_MART_ARPU_SEGMENT
-- =====================================================================
-- SP_MART_ARPU_SEGMENT: ARPU and revenue by segment and province
-- Includes subtotals (ROLLUP), share of the total and MoM change.
-- =====================================================================

-- TODO: manual review required: confirm that the wrapper/worker split keeps the expected transaction boundaries and log persistence.
-- The atomic work is split out so the MERGE is rolled back on error and the wrapper can log the failure afterwards.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_mart.sp_mart_arpu_segment_worker(
    IN p_period STRING,
    OUT p_rows BIGINT
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN ATOMIC
    -- The YYYYMM date always represents the first day of the month; TIMESTAMPADD keeps the calculation of the previous period.
    DECLARE v_prev_period STRING DEFAULT date_format(timestampadd(MONTH, -1, to_date(p_period, 'yyyyMM')), 'yyyyMM');

    -- Oracle MERGE converted to three-part Unity Catalog names and snake_case identifiers.
    MERGE INTO dwh_migration.dwh_mart.mart_arpu_segment AS tgt
    USING (
        WITH current AS (
            SELECT nvl(nullif(f.segment, ''), 'TOTAL') AS segment,
                   nvl(nullif(dc.province, ''), 'TOTAL') AS province,
                   count(DISTINCT f.customer_id) AS num_customers,
                   sum(f.total_amount) AS total_revenue,
                   -- TODO: manual review required: verify that the flattened function exists with this name and signature in Unity Catalog.
                   dwh_migration.dwh_core.pkg_billing_f_calc_arpu(
                       sum(f.base_amount),
                       sum(f.active_lines)
                   ) AS avg_arpu,
                   grouping_id(f.segment, dc.province) AS gid
            FROM dwh_migration.dwh_core.fact_monthly_billing AS f
            JOIN dwh_migration.dwh_core.dim_customer AS dc
              ON dc.customer_id = f.customer_id
             AND dc.is_current = 'Y'
            WHERE f.period = p_period
              -- Subsidiaries of corporate groups are reported in the group's province
              AND NOT EXISTS (
                  SELECT 1
                  FROM dwh_migration.dwh_mart.v_business_hierarchy AS j
                  WHERE j.customer_id = f.customer_id
                    AND j.level > 2
              )
            GROUP BY ROLLUP (f.segment, dc.province)
        )
        SELECT p_period AS period,
               a.segment,
               a.province,
               a.num_customers,
               a.total_revenue,
               a.avg_arpu,
               -- RATIO_TO_REPORT is expressed as the value divided by the equivalent window sum.
               round(
                   100 * decode(a.gid, 0, a.total_revenue)
                       / sum(decode(a.gid, 0, a.total_revenue)) OVER (),
                   2
               ) AS revenue_share_pct,
               round(
                   100 * (a.avg_arpu - ant.avg_arpu) / nullif(ant.avg_arpu, 0),
                   2
               ) AS arpu_mom_change_pct
        FROM current AS a
        LEFT JOIN dwh_migration.dwh_mart.mart_arpu_segment AS ant
               ON ant.period = v_prev_period
              AND ant.segment = a.segment
              AND ant.province = a.province
    ) AS src
    ON tgt.period = src.period
   AND tgt.segment = src.segment
   AND tgt.province = src.province
    WHEN MATCHED THEN UPDATE SET
        tgt.num_customers = src.num_customers,
        tgt.total_revenue = src.total_revenue,
        tgt.avg_arpu = src.avg_arpu,
        tgt.revenue_share_pct = src.revenue_share_pct,
        tgt.arpu_mom_change_pct = src.arpu_mom_change_pct,
        -- SYSDATE keeps its time component as CURRENT_TIMESTAMP.
        tgt.load_date = current_timestamp()
    WHEN NOT MATCHED THEN INSERT (
        period,
        segment,
        province,
        num_customers,
        total_revenue,
        avg_arpu,
        revenue_share_pct,
        arpu_mom_change_pct,
        load_date
    ) VALUES (
        src.period,
        src.segment,
        src.province,
        src.num_customers,
        src.total_revenue,
        src.avg_arpu,
        src.revenue_share_pct,
        src.arpu_mom_change_pct,
        current_timestamp()
    );

    -- SQL%ROWCOUNT is captured immediately through GET DIAGNOSTICS.
    GET DIAGNOSTICS p_rows = ROW_COUNT;
END;

-- The wrapper replaces the Oracle PKG_LOG calls with writes to the corporate process table.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_mart.sp_mart_arpu_segment(
    IN p_period STRING
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    -- CONSTANT VARCHAR2 is converted to a STRING variable initialized at the start of the block.
    DECLARE c_process STRING DEFAULT 'SP_MART_ARPU_SEGMENT';
    DECLARE v_rows BIGINT DEFAULT 0;
    DECLARE v_error STRING;

    -- EXCEPTION WHEN OTHERS is converted to an EXIT HANDLER declared before the executable statements.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        -- SQLERRM is obtained through GET DIAGNOSTICS and RAISE is converted to RESIGNAL.
        GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
        INSERT INTO dwh_migration.dwh_core.process_log (
            process,
            step,
            status,
            rows_affected,
            message,
            logged_at
        ) VALUES (
            c_process,
            p_period,
            'ERROR',
            NULL,
            v_error,
            current_timestamp()
        );
        RESIGNAL;
    END;

    INSERT INTO dwh_migration.dwh_core.process_log (
        process,
        step,
        status,
        rows_affected,
        message,
        logged_at
    ) VALUES (
        c_process,
        p_period,
        'START',
        NULL,
        NULL,
        current_timestamp()
    );

    -- The worker call replaces the transactional body and returns the rows affected.
    CALL dwh_migration.dwh_mart.sp_mart_arpu_segment_worker(p_period, v_rows);

    INSERT INTO dwh_migration.dwh_core.process_log (
        process,
        step,
        status,
        rows_affected,
        message,
        logged_at
    ) VALUES (
        c_process,
        p_period,
        'END',
        v_rows,
        NULL,
        current_timestamp()
    );
END;
