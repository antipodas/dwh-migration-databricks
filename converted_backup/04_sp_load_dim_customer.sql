-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DWH_CORE.SP_LOAD_DIM_CUSTOMER
-- =====================================================================
-- SP_LOAD_DIM_CUSTOMER: SCD type 2 load of the customer dimension
-- Detects changes in segment / province / name / parent customer
-- by comparing an attributes hash against the current version.
-- =====================================================================

-- TODO: manual review required: BEGIN ATOMIC and the wrapper keep the final COMMIT/ROLLBACK; confirm that no caller depends on controlling that transaction externally.
-- Atomic helper procedure so the load and its success log rows are committed or rolled back as one unit.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.sp_load_dim_customer_worker()
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN ATOMIC
    -- Oracle declarations moved to the start of the SQL block.
    DECLARE c_process STRING DEFAULT 'SP_LOAD_DIM_CUSTOMER';
    DECLARE v_closed BIGINT DEFAULT 0;
    DECLARE v_new BIGINT DEFAULT 0;
    -- TRUNC(SYSDATE) is converted to the current session date.
    DECLARE v_today DATE DEFAULT current_date();

    -- The PKG_LOG.P_START call is replaced by the equivalent write to the Delta process log.
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, 'CLOSE_VERSIONS', 'START', NULL, NULL, current_timestamp());

    -- 1) Close current versions whose attributes have changed
    -- Objects are qualified in Unity Catalog, empty strings are normalized, and SHA256 is expressed with sha2.
    -- The Oracle UPDATE WHERE clause is moved to the MERGE WHEN MATCHED condition.
    MERGE INTO dwh_migration.dwh_core.dim_customer AS d
    USING (
        SELECT
            s.customer_id,
            upper(sha2(concat_ws('',
                nvl(nullif(s.name, ''), '#'), '|',
                nvl(nullif(s.segment, ''), '#'), '|',
                nvl(nullif(s.province, ''), '#'), '|',
                nvl(cast(s.parent_customer_id AS STRING), '#')
            ), 256)) AS hash_new
        FROM dwh_migration.dwh_stg.stg_customers AS s
    ) AS src
    ON d.customer_id = src.customer_id AND d.is_current = 'Y'
    WHEN MATCHED AND d.attributes_hash <> src.hash_new THEN
        UPDATE SET
            d.valid_to = v_today - INTERVAL 1 DAY,
            d.is_current = 'N';

    -- SQL%ROWCOUNT is replaced by diagnostics captured immediately after the MERGE.
    GET DIAGNOSTICS v_closed = ROW_COUNT;

    -- The PKG_LOG.P_END call is replaced by the equivalent write to the Delta process log.
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, 'CLOSE_VERSIONS', 'END', v_closed, NULL, current_timestamp());

    -- 2) Insert new versions (new or modified customers)
    -- The PKG_LOG.P_START call is replaced by the equivalent write to the Delta process log.
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, 'NEW_VERSIONS', 'START', NULL, NULL, current_timestamp());

    -- The sequence-backed sk_customer key is omitted so the target IDENTITY column generates it.
    -- Names, the date literal, NULL-safe concatenation and the SHA256 hash are converted to Databricks equivalents.
    INSERT INTO dwh_migration.dwh_core.dim_customer
        (customer_id, tax_id, name, segment, province, parent_customer_id,
         signup_date, valid_from, valid_to, is_current, attributes_hash)
    SELECT
        s.customer_id,
        upper(trim(s.tax_id)),
        s.name,
        decode(s.segment, 'RES', 'RESIDENTIAL', 'SME', 'SME', 'ENT', 'ENTERPRISE', s.segment),
        nvl(nullif(s.province, ''), 'UNKNOWN'),
        s.parent_customer_id,
        s.signup_date,
        v_today,
        to_date('31/12/9999', 'dd/MM/yyyy'),
        'Y',
        upper(sha2(concat_ws('',
            nvl(nullif(s.name, ''), '#'), '|',
            nvl(nullif(s.segment, ''), '#'), '|',
            nvl(nullif(s.province, ''), '#'), '|',
            nvl(cast(s.parent_customer_id AS STRING), '#')
        ), 256))
    FROM dwh_migration.dwh_stg.stg_customers AS s
    WHERE NOT EXISTS (
        SELECT 1
        FROM dwh_migration.dwh_core.dim_customer AS d
        WHERE d.customer_id = s.customer_id
          AND d.is_current = 'Y'
    );

    -- SQL%ROWCOUNT is replaced by diagnostics captured immediately after the INSERT.
    GET DIAGNOSTICS v_new = ROW_COUNT;

    -- The PKG_LOG.P_END call is replaced by the equivalent write to the Delta process log.
    INSERT INTO dwh_migration.dwh_core.process_log
        (process, step, status, rows_affected, message, logged_at)
    VALUES
        (c_process, 'NEW_VERSIONS', 'END', v_new, NULL, current_timestamp());

    -- COMMIT is removed because BEGIN ATOMIC automatically commits the whole unit.
    -- DBMS_OUTPUT.PUT_LINE is removed; the results are persisted in process_log.
END;

-- Wrapper with the original public name; the handler replaces EXCEPTION WHEN OTHERS, ROLLBACK, SQLERRM and RAISE.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.sp_load_dim_customer()
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    -- Diagnostic variable declared before the handler.
    DECLARE v_error_msg STRING;
    -- The handler logs the error after the worker's automatic rollback and re-raises it.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        -- SQLERRM is obtained through GET DIAGNOSTICS.
        GET DIAGNOSTICS CONDITION 1 v_error_msg = MESSAGE_TEXT;
        -- The PKG_LOG.P_ERROR call is replaced by the equivalent write to the Delta process log.
        INSERT INTO dwh_migration.dwh_core.process_log
            (process, step, status, rows_affected, message, logged_at)
        VALUES
            ('SP_LOAD_DIM_CUSTOMER', 'GENERAL', 'ERROR', NULL, v_error_msg, current_timestamp());
        -- RAISE is converted to RESIGNAL to keep the original exception.
        RESIGNAL;
    END;

    -- The public procedure delegates the transaction unit to the atomic worker.
    CALL dwh_migration.dwh_core.sp_load_dim_customer_worker();
END;
