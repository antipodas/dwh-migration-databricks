-- =====================================================================
-- SP_MART_CHURN_RISK: churn risk score (disconnection / porting) per customer
-- Signals: usage drop (30d vs prior 30d), incidents 90d,
--          porting requests, unpaid invoices and tenure.
-- =====================================================================

CREATE OR REPLACE PROCEDURE DWH_MART.SP_MART_CHURN_RISK (p_calc_date IN DATE DEFAULT TRUNC(SYSDATE)) AS
    c_process CONSTANT VARCHAR2(50) := 'SP_MART_CHURN_RISK';
    v_last_period VARCHAR2(6) := TO_CHAR(ADD_MONTHS(p_calc_date, -1), 'YYYYMM');
BEGIN
    DWH_CORE.PKG_LOG.P_START(c_process, TO_CHAR(p_calc_date, 'YYYYMMDD'));

    EXECUTE IMMEDIATE 'TRUNCATE TABLE DWH_MART.MART_CHURN_RISK';

    INSERT INTO DWH_MART.MART_CHURN_RISK
    WITH usage AS (
        SELECT f.CUSTOMER_ID,
               SUM(CASE WHEN f.TRAFFIC_DATE >= p_calc_date - 30 THEN f.DATA_MB + f.VOICE_MINUTES ELSE 0 END) AS USAGE_30D,
               SUM(CASE WHEN f.TRAFFIC_DATE <  p_calc_date - 30 THEN f.DATA_MB + f.VOICE_MINUTES ELSE 0 END) AS USAGE_30D_PREV
        FROM DWH_CORE.FACT_DAILY_TRAFFIC f
        WHERE f.TRAFFIC_DATE >= p_calc_date - 60
          AND f.TRAFFIC_DATE <  p_calc_date
        GROUP BY f.CUSTOMER_ID
    ),
    porting AS (
        SELECT l.CUSTOMER_ID,
               COUNT(*) AS PORTING_COUNT,
               LISTAGG(DISTINCT p.TARGET_OPERATOR, ', ') WITHIN GROUP (ORDER BY p.TARGET_OPERATOR) AS TARGET_OPERATORS
        FROM DWH_STG.STG_PORTING p, DWH_STG.STG_LINES l
        WHERE p.LINE_ID = l.LINE_ID
          AND p.REQUEST_DATE >= ADD_MONTHS(p_calc_date, -6)
        GROUP BY l.CUSTOMER_ID
    ),
    base AS (
        SELECT dc.CUSTOMER_ID,
               dc.SEGMENT,
               dc.PROVINCE,
               -- ARPU of the last billed period (correlated scalar subquery)
               (SELECT ff.ARPU
                  FROM DWH_CORE.FACT_MONTHLY_BILLING ff
                 WHERE ff.CUSTOMER_ID = dc.CUSTOMER_ID
                   AND ff.PERIOD = v_last_period
                   AND ROWNUM = 1)                                         AS LAST_MONTH_ARPU,
               ROUND(100 * (NVL(c.USAGE_30D, 0) - NVL(c.USAGE_30D_PREV, 0))
                         / NULLIF(c.USAGE_30D_PREV, 0), 2)              AS USAGE_CHANGE_PCT,
               (SELECT COUNT(*)
                  FROM DWH_STG.STG_INCIDENTS i
                 WHERE i.CUSTOMER_ID = dc.CUSTOMER_ID
                   AND i.OPENED_AT >= p_calc_date - 90)          AS INCIDENTS_90D,
               NVL(pt.PORTING_COUNT, 0)                               AS PORTING_COUNT,
               pt.TARGET_OPERATORS,
               MONTHS_BETWEEN(p_calc_date, dc.SIGNUP_DATE)              AS TENURE_MONTHS
        FROM DWH_CORE.DIM_CUSTOMER dc, usage c, porting pt
        WHERE dc.IS_CURRENT  = 'Y'
          AND dc.CUSTOMER_ID = c.CUSTOMER_ID (+)
          AND dc.CUSTOMER_ID = pt.CUSTOMER_ID (+)
    ),
    scored AS (
        SELECT b.*,
               LEAST(100,
                     GREATEST(0, -NVL(b.USAGE_CHANGE_PCT, 0)) * 0.4
                   + b.INCIDENTS_90D * 8
                   + b.PORTING_COUNT * 25
                   + DECODE(SIGN(b.TENURE_MONTHS - 12), -1, 10, 0)) AS RISK_SCORE
        FROM base b
    )
    SELECT s.CUSTOMER_ID,
           s.SEGMENT,
           s.PROVINCE,
           s.LAST_MONTH_ARPU,
           s.USAGE_CHANGE_PCT,
           s.INCIDENTS_90D,
           s.PORTING_COUNT,
           s.TARGET_OPERATORS,
           ROUND(s.RISK_SCORE, 2),
           CASE WHEN s.RISK_SCORE >= 60 THEN 'HIGH'
                WHEN s.RISK_SCORE >= 30 THEN 'MEDIUM'
                ELSE 'LOW' END,
           DENSE_RANK() OVER (PARTITION BY s.PROVINCE ORDER BY s.RISK_SCORE DESC, s.LAST_MONTH_ARPU DESC NULLS LAST),
           p_calc_date
    FROM scored s;

    DWH_CORE.PKG_LOG.P_END(c_process, 'INSERT', SQL%ROWCOUNT);

    -- Customers disconnected in staging must not appear in the mart
    DELETE FROM DWH_MART.MART_CHURN_RISK m
    WHERE m.CUSTOMER_ID IN (
        SELECT CUSTOMER_ID FROM DWH_CORE.DIM_CUSTOMER WHERE IS_CURRENT = 'Y'
        MINUS
        SELECT DISTINCT CUSTOMER_ID FROM DWH_STG.STG_LINES WHERE STATUS IN ('A', 'S')
    );

    COMMIT;
    DWH_CORE.PKG_LOG.P_END(c_process, 'PURGE_DISCONNECTED', SQL%ROWCOUNT);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DWH_CORE.PKG_LOG.P_ERROR(c_process, 'GENERAL', SQLERRM);
        RAISE;
END SP_MART_CHURN_RISK;
/
