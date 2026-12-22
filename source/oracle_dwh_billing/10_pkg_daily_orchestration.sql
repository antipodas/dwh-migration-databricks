-- =====================================================================
-- PKG_ORCHESTRATION: daily chain of the DWH (run by DBMS_SCHEDULER)
--   1. Customer dimension   2. Day's traffic   3. Billing (day 3)
--   4. Marts               5. Statistics + warning email
-- =====================================================================

CREATE OR REPLACE PACKAGE DWH_CORE.PKG_ORCHESTRATION AS
    PROCEDURE P_DAILY_CHAIN (p_date IN DATE DEFAULT TRUNC(SYSDATE) - 1);
END PKG_ORCHESTRATION;
/

CREATE OR REPLACE PACKAGE BODY DWH_CORE.PKG_ORCHESTRATION AS

    c_process CONSTANT VARCHAR2(50) := 'PKG_ORCHESTRATION.P_DAILY_CHAIN';

    PROCEDURE P_STATISTICS (p_owner IN VARCHAR2, p_table IN VARCHAR2) IS
    BEGIN
        DBMS_STATS.GATHER_TABLE_STATS(ownname => p_owner, tabname => p_table,
                                      estimate_percent => DBMS_STATS.AUTO_SAMPLE_SIZE,
                                      cascade => TRUE, degree => 8);
    END P_STATISTICS;

    PROCEDURE P_DAILY_CHAIN (p_date IN DATE DEFAULT TRUNC(SYSDATE) - 1) IS
        v_closed_period VARCHAR2(6) := TO_CHAR(ADD_MONTHS(p_date, -1), 'YYYYMM');
        v_sql             VARCHAR2(500);
    BEGIN
        DWH_CORE.PKG_LOG.P_START(c_process, TO_CHAR(p_date, 'YYYYMMDD'));

        DWH_CORE.SP_LOAD_DIM_CUSTOMER;
        DWH_CORE.SP_LOAD_FACT_TRAFFIC(p_date);

        -- The previous month's billing is closed on day 3
        IF TO_CHAR(p_date, 'DD') = '03' THEN
            DWH_CORE.PKG_BILLING.P_LOAD_MONTHLY_FACT(v_closed_period);
            DWH_MART.SP_MART_ARPU_SEGMENT(v_closed_period);
        END IF;

        DWH_MART.SP_MART_CHURN_RISK(p_date + 1);

        FOR t IN (SELECT OWNER, TABLE_NAME
                    FROM ALL_TABLES
                   WHERE OWNER IN ('DWH_CORE', 'DWH_MART')
                     AND TABLE_NAME LIKE 'FACT\_%' ESCAPE '\'
                      OR TABLE_NAME LIKE 'MART\_%' ESCAPE '\') LOOP
            P_STATISTICS(t.OWNER, t.TABLE_NAME);
        END LOOP;

        v_sql := 'BEGIN DWH_CORE.PKG_LOG.P_END(:1, :2, NULL); END;';
        EXECUTE IMMEDIATE v_sql USING c_process, TO_CHAR(p_date, 'YYYYMMDD');

        UTL_MAIL.SEND(sender     => 'dwh-noreply@company.example',
                      recipients => 'bi-operations@company.example',
                      subject    => 'DWH billing - daily chain OK ' || TO_CHAR(p_date, 'DD/MM/YYYY'),
                      message    => 'The daily chain finished successfully.');
    EXCEPTION
        WHEN OTHERS THEN
            DWH_CORE.PKG_LOG.P_ERROR(c_process, TO_CHAR(p_date, 'YYYYMMDD'), SQLERRM);
            UTL_MAIL.SEND(sender     => 'dwh-noreply@company.example',
                          recipients => 'bi-operations@company.example',
                          subject    => 'DWH billing - ERROR daily chain ' || TO_CHAR(p_date, 'DD/MM/YYYY'),
                          message    => SQLERRM);
            RAISE;
    END P_DAILY_CHAIN;

END PKG_ORCHESTRATION;
/

BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'DWH_CORE.JOB_DAILY_CHAIN',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN DWH_CORE.PKG_ORCHESTRATION.P_DAILY_CHAIN; END;',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=DAILY; BYHOUR=4; BYMINUTE=30',
        enabled         => TRUE,
        comments        => 'Daily DWH billing chain');
END;
/
