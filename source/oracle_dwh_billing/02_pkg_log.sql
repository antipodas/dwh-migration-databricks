-- =====================================================================
-- PKG_LOG: process traceability for the DWH
-- Uses an autonomous transaction so the log persists even if the calling
-- process issues a ROLLBACK.
-- =====================================================================

CREATE OR REPLACE PACKAGE DWH_CORE.PKG_LOG AS
    PROCEDURE P_START (p_process IN VARCHAR2, p_step IN VARCHAR2);
    PROCEDURE P_END    (p_process IN VARCHAR2, p_step IN VARCHAR2, p_rows IN NUMBER);
    PROCEDURE P_ERROR  (p_process IN VARCHAR2, p_step IN VARCHAR2, p_message IN VARCHAR2);
END PKG_LOG;
/

CREATE OR REPLACE PACKAGE BODY DWH_CORE.PKG_LOG AS

    PROCEDURE P_WRITE (p_process IN VARCHAR2, p_step IN VARCHAR2,
                       p_status IN VARCHAR2, p_rows IN NUMBER, p_message IN VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO DWH_CORE.PROCESS_LOG (PROCESS, STEP, STATUS, ROWS_AFFECTED, MESSAGE, LOGGED_AT)
        VALUES (p_process, p_step, p_status, p_rows, SUBSTR(p_message, 1, 4000), SYSTIMESTAMP);
        COMMIT;
    END P_WRITE;

    PROCEDURE P_START (p_process IN VARCHAR2, p_step IN VARCHAR2) IS
    BEGIN
        P_WRITE(p_process, p_step, 'START', NULL, NULL);
    END P_START;

    PROCEDURE P_END (p_process IN VARCHAR2, p_step IN VARCHAR2, p_rows IN NUMBER) IS
    BEGIN
        P_WRITE(p_process, p_step, 'OK', p_rows, NULL);
    END P_END;

    PROCEDURE P_ERROR (p_process IN VARCHAR2, p_step IN VARCHAR2, p_message IN VARCHAR2) IS
    BEGIN
        P_WRITE(p_process, p_step, 'ERROR', NULL, p_message || ' | ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    END P_ERROR;

END PKG_LOG;
/
