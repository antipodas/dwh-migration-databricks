-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DWH_CORE.PKG_LOG
-- =====================================================================
-- PKG_LOG: process traceability for the DWH
-- Uses an autonomous transaction so the log persists even if the
-- calling process does ROLLBACK.
-- =====================================================================
-- TODO: manual review required: the package is flattened into standalone procedures; update the callers to use the pkg_log_ prefixed names.
-- The private package member is flattened as a standalone procedure with the internal suffix.
-- Parameter modes, types and identifiers are converted to Databricks SQL and Unity Catalog.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.pkg_log_p_write_internal(
    IN p_process STRING,
    IN p_step STRING,
    IN p_status STRING,
    IN p_rows DECIMAL(38, 0),
    IN p_message STRING
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    -- TODO: manual review required: PRAGMA AUTONOMOUS_TRANSACTION and COMMIT were removed; confirm that the audit log must persist independently of the caller's rollback, or redesign the persistence.
    -- assumption: the per-value time zone offset of SYSTIMESTAMP does not need to be kept.
    -- SUBSTR is protected with NULLIF to keep the Oracle semantics where an empty string equals NULL.
    INSERT INTO dwh_migration.dwh_core.process_log (
        process,
        step,
        status,
        rows_affected,
        message,
        logged_at
    )
    VALUES (
        p_process,
        p_step,
        p_status,
        p_rows,
        NULLIF(SUBSTR(p_message, 1, 4000), ''),
        current_timestamp()
    );
END;

-- Deployment guide: replace the placeholder before applying both statements together.
-- REVOKE EXECUTE ON PROCEDURE dwh_migration.dwh_core.pkg_log_p_write_internal FROM `account users`;
-- GRANT EXECUTE ON PROCEDURE dwh_migration.dwh_core.pkg_log_p_write_internal TO `<owning service principal>`;

-- The public procedure is flattened and the internal call is rewritten with CALL to the Unity Catalog name.
-- TODO: manual review required: verify the requalified call to the former private member p_write.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.pkg_log_p_start(
    IN p_process STRING,
    IN p_step STRING
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    CALL dwh_migration.dwh_core.pkg_log_p_write_internal(
        p_process,
        p_step,
        'START',
        NULL,
        NULL
    );
END;

-- The public procedure is flattened; NUMBER is typed as a decimal integer because it represents rows affected.
-- TODO: manual review required: verify the requalified call to the former private member p_write.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.pkg_log_p_end(
    IN p_process STRING,
    IN p_step STRING,
    IN p_rows DECIMAL(38, 0)
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    CALL dwh_migration.dwh_core.pkg_log_p_write_internal(
        p_process,
        p_step,
        'OK',
        p_rows,
        NULL
    );
END;

-- The public procedure is flattened and keeps the received message; the Oracle backtrace has no direct SQL equivalent.
-- TODO: manual review required: DBMS_UTILITY.FORMAT_ERROR_BACKTRACE has no equivalent in DBSQL SQL; capture the diagnostic in the orchestrator and append it to p_message.
-- TODO: manual review required: verify the requalified call to the former private member p_write.
CREATE OR REPLACE PROCEDURE dwh_migration.dwh_core.pkg_log_p_error(
    IN p_process STRING,
    IN p_step STRING,
    IN p_message STRING
)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
    CALL dwh_migration.dwh_core.pkg_log_p_write_internal(
        p_process,
        p_step,
        'ERROR',
        NULL,
        p_message
    );
END;
