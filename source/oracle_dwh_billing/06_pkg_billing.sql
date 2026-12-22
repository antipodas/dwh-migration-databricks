-- =====================================================================
-- PKG_BILLING: monthly billing facts per customer
--   F_CALC_ARPU           -> ARPU = base amount / active lines
--   P_LOAD_MONTHLY_FACT   -> loads FACT_MONTHLY_BILLING for one period
-- =====================================================================

CREATE OR REPLACE PACKAGE DWH_CORE.PKG_BILLING AS
    FUNCTION  F_CALC_ARPU (p_base_amount IN NUMBER, p_num_lines IN NUMBER) RETURN NUMBER DETERMINISTIC;
    PROCEDURE P_LOAD_MONTHLY_FACT (p_period IN VARCHAR2);
END PKG_BILLING;
/

CREATE OR REPLACE PACKAGE BODY DWH_CORE.PKG_BILLING AS

    c_process CONSTANT VARCHAR2(50) := 'PKG_BILLING.P_LOAD_MONTHLY_FACT';

    TYPE t_tab_fact IS TABLE OF DWH_CORE.FACT_MONTHLY_BILLING%ROWTYPE;

    FUNCTION F_CALC_ARPU (p_base_amount IN NUMBER, p_num_lines IN NUMBER) RETURN NUMBER DETERMINISTIC IS
    BEGIN
        IF NVL(p_num_lines, 0) = 0 THEN
            RETURN 0;
        END IF;
        RETURN ROUND(p_base_amount / p_num_lines, 2);
    END F_CALC_ARPU;

    PROCEDURE P_LOAD_MONTHLY_FACT (p_period IN VARCHAR2) IS
        v_month_start  DATE := TO_DATE(p_period || '01', 'YYYYMMDD');
        v_month_end    DATE := LAST_DAY(TO_DATE(p_period || '01', 'YYYYMMDD'));
        v_data     t_tab_fact;

        CURSOR c_fact IS
            SELECT p_period                                          AS PERIOD,
                   f.CUSTOMER_ID,
                   dc.SEGMENT,
                   NVL(ln.NUM_LINES, 0)                              AS ACTIVE_LINES,
                   SUM(f.BASE_AMOUNT)                                AS BASE_AMOUNT,
                   SUM(f.TOTAL_AMOUNT)                               AS TOTAL_AMOUNT,
                   SUM(DECODE(f.PAYMENT_STATUS, 'UNPAID', f.TOTAL_AMOUNT, 0)) AS UNPAID_AMOUNT,
                   F_CALC_ARPU(SUM(f.BASE_AMOUNT), NVL(ln.NUM_LINES, 0)) AS ARPU,
                   TRUNC(MONTHS_BETWEEN(v_month_end, dc.SIGNUP_DATE))   AS TENURE_MONTHS,
                   SYSDATE                                           AS LOAD_DATE
            FROM DWH_STG.STG_INVOICES f
            JOIN DWH_CORE.DIM_CUSTOMER dc
              ON dc.CUSTOMER_ID = f.CUSTOMER_ID
             AND dc.IS_CURRENT  = 'Y'
            LEFT JOIN (
                SELECT l.CUSTOMER_ID, COUNT(*) AS NUM_LINES
                FROM DWH_STG.STG_LINES l
                WHERE l.SIGNUP_DATE <= v_month_end
                  AND (l.DISCONNECT_DATE IS NULL OR l.DISCONNECT_DATE > v_month_end)
                GROUP BY l.CUSTOMER_ID
            ) ln ON ln.CUSTOMER_ID = f.CUSTOMER_ID
            WHERE f.PERIOD = p_period
            GROUP BY f.CUSTOMER_ID, dc.SEGMENT, ln.NUM_LINES, dc.SIGNUP_DATE;

    BEGIN
        DWH_CORE.PKG_LOG.P_START(c_process, p_period);

        IF v_month_start > TRUNC(SYSDATE, 'MM') THEN
            RAISE_APPLICATION_ERROR(-20001, 'Future period not allowed: ' || p_period);
        END IF;

        EXECUTE IMMEDIATE 'ALTER TABLE DWH_CORE.FACT_MONTHLY_BILLING TRUNCATE PARTITION FOR (''' || p_period || ''')';

        OPEN c_fact;
        LOOP
            FETCH c_fact BULK COLLECT INTO v_data LIMIT 10000;
            EXIT WHEN v_data.COUNT = 0;

            FORALL i IN 1 .. v_data.COUNT
                INSERT INTO DWH_CORE.FACT_MONTHLY_BILLING VALUES v_data(i);

            COMMIT;
        END LOOP;
        CLOSE c_fact;

        DWH_CORE.PKG_LOG.P_END(c_process, p_period, NULL);

    EXCEPTION
        WHEN OTHERS THEN
            IF c_fact%ISOPEN THEN CLOSE c_fact; END IF;
            ROLLBACK;
            DWH_CORE.PKG_LOG.P_ERROR(c_process, p_period, SQLERRM);
            RAISE;
    END P_LOAD_MONTHLY_FACT;

END PKG_BILLING;
/
