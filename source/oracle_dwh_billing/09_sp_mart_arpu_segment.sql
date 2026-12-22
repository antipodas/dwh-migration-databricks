-- =====================================================================
-- SP_MART_ARPU_SEGMENT: ARPU and revenue by segment and province
-- Includes subtotals (ROLLUP), share of the total and MoM change.
-- =====================================================================

CREATE OR REPLACE PROCEDURE DWH_MART.SP_MART_ARPU_SEGMENT (p_period IN VARCHAR2) AS
    c_process   CONSTANT VARCHAR2(50) := 'SP_MART_ARPU_SEGMENT';
    v_prev_period VARCHAR2(6) := TO_CHAR(ADD_MONTHS(TO_DATE(p_period, 'YYYYMM'), -1), 'YYYYMM');
    v_rows      NUMBER;
BEGIN
    DWH_CORE.PKG_LOG.P_START(c_process, p_period);

    MERGE INTO DWH_MART.MART_ARPU_SEGMENT tgt
    USING (
        WITH current AS (
            SELECT NVL(f.SEGMENT, 'TOTAL')                              AS SEGMENT,
                   NVL(dc.PROVINCE, 'TOTAL')                            AS PROVINCE,
                   COUNT(DISTINCT f.CUSTOMER_ID)                          AS NUM_CUSTOMERS,
                   SUM(f.TOTAL_AMOUNT)                                  AS TOTAL_REVENUE,
                   DWH_CORE.PKG_BILLING.F_CALC_ARPU(SUM(f.BASE_AMOUNT), SUM(f.ACTIVE_LINES)) AS AVG_ARPU,
                   GROUPING_ID(f.SEGMENT, dc.PROVINCE)                 AS GID
            FROM DWH_CORE.FACT_MONTHLY_BILLING f
            JOIN DWH_CORE.DIM_CUSTOMER dc
              ON dc.CUSTOMER_ID = f.CUSTOMER_ID AND dc.IS_CURRENT = 'Y'
            WHERE f.PERIOD = p_period
              -- Subsidiaries of business groups are reported under the group's province
              AND NOT EXISTS (SELECT 1 FROM DWH_MART.V_BUSINESS_HIERARCHY j
                               WHERE j.CUSTOMER_ID = f.CUSTOMER_ID AND j.LEVEL > 2)
            GROUP BY ROLLUP (f.SEGMENT, dc.PROVINCE)
        )
        SELECT p_period AS PERIOD,
               a.SEGMENT,
               a.PROVINCE,
               a.NUM_CUSTOMERS,
               a.TOTAL_REVENUE,
               a.AVG_ARPU,
               ROUND(100 * RATIO_TO_REPORT(DECODE(a.GID, 0, a.TOTAL_REVENUE)) OVER (), 2) AS REVENUE_SHARE_PCT,
               ROUND(100 * (a.AVG_ARPU - prev.AVG_ARPU) / NULLIF(prev.AVG_ARPU, 0), 2)  AS ARPU_MOM_CHANGE_PCT
        FROM current a
        LEFT JOIN DWH_MART.MART_ARPU_SEGMENT prev
               ON prev.PERIOD   = v_prev_period
              AND prev.SEGMENT  = a.SEGMENT
              AND prev.PROVINCE = a.PROVINCE
    ) src
    ON (tgt.PERIOD = src.PERIOD AND tgt.SEGMENT = src.SEGMENT AND tgt.PROVINCE = src.PROVINCE)
    WHEN MATCHED THEN UPDATE SET
        tgt.NUM_CUSTOMERS          = src.NUM_CUSTOMERS,
        tgt.TOTAL_REVENUE          = src.TOTAL_REVENUE,
        tgt.AVG_ARPU               = src.AVG_ARPU,
        tgt.REVENUE_SHARE_PCT      = src.REVENUE_SHARE_PCT,
        tgt.ARPU_MOM_CHANGE_PCT    = src.ARPU_MOM_CHANGE_PCT,
        tgt.LOAD_DATE              = SYSDATE
    WHEN NOT MATCHED THEN INSERT
        (PERIOD, SEGMENT, PROVINCE, NUM_CUSTOMERS, TOTAL_REVENUE, AVG_ARPU,
         REVENUE_SHARE_PCT, ARPU_MOM_CHANGE_PCT, LOAD_DATE)
    VALUES
        (src.PERIOD, src.SEGMENT, src.PROVINCE, src.NUM_CUSTOMERS, src.TOTAL_REVENUE, src.AVG_ARPU,
         src.REVENUE_SHARE_PCT, src.ARPU_MOM_CHANGE_PCT, SYSDATE);

    v_rows := SQL%ROWCOUNT;
    COMMIT;
    DWH_CORE.PKG_LOG.P_END(c_process, p_period, v_rows);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DWH_CORE.PKG_LOG.P_ERROR(c_process, p_period, SQLERRM);
        RAISE;
END SP_MART_ARPU_SEGMENT;
/
