-- =====================================================================
-- SP_LOAD_FACT_TRAFFIC: aggregates the day's CDRs at line level
-- Re-runnable: deletes the day's partition before inserting.
-- =====================================================================

CREATE OR REPLACE PROCEDURE DWH_CORE.SP_LOAD_FACT_TRAFFIC (p_date IN DATE DEFAULT TRUNC(SYSDATE) - 1) AS
    c_process CONSTANT VARCHAR2(50) := 'SP_LOAD_FACT_TRAFFIC';
    v_date    DATE := TRUNC(p_date);
    v_rows    NUMBER;
BEGIN
    DWH_CORE.PKG_LOG.P_START(c_process, TO_CHAR(v_date, 'YYYYMMDD'));

    DELETE FROM DWH_CORE.FACT_DAILY_TRAFFIC WHERE TRAFFIC_DATE = v_date;

    INSERT /*+ APPEND PARALLEL(8) */ INTO DWH_CORE.FACT_DAILY_TRAFFIC
        (TRAFFIC_DATE, LINE_ID, CUSTOMER_ID, TARIFF_CODE, VOICE_MINUTES, DATA_MB, SMS_COUNT,
         ROAMING_MINUTES, OUT_OF_BUNDLE_AMOUNT, PCT_DATA_BUNDLE_USED, LOAD_DATE)
    SELECT v_date,
           l.LINE_ID,
           l.CUSTOMER_ID,
           l.TARIFF_CODE,
           ROUND(SUM(DECODE(c.EVENT_TYPE, 'VOICE', c.DURATION_SEC, 0)) / 60, 2),
           ROUND(SUM(DECODE(c.EVENT_TYPE, 'DATA', c.MB_CONSUMED, 0)), 3),
           SUM(DECODE(c.EVENT_TYPE, 'SMS', 1, 0)),
           ROUND(SUM(CASE WHEN c.EVENT_TYPE = 'ROAMING' OR c.DESTINATION_COUNTRY <> 'ESP'
                          THEN NVL(c.DURATION_SEC, 0) ELSE 0 END) / 60, 2),
           NVL(SUM(c.AMOUNT), 0),
           -- % of the monthly data bundle used on the day (GB -> MB)
           NVL2(t.GB_INCLUDED,
                ROUND(100 * SUM(DECODE(c.EVENT_TYPE, 'DATA', c.MB_CONSUMED, 0)) / (t.GB_INCLUDED * 1024), 2),
                NULL),
           SYSDATE
    FROM DWH_STG.STG_CDR c,
         DWH_STG.STG_LINES l,
         DWH_STG.STG_TARIFFS t
    WHERE c.LINE_ID      = l.LINE_ID
      AND l.TARIFF_CODE    = t.TARIFF_CODE (+)
      AND c.START_DATETIME >= v_date
      AND c.START_DATETIME <  v_date + 1
      AND l.STATUS IN ('A', 'S')
    GROUP BY l.LINE_ID, l.CUSTOMER_ID, l.TARIFF_CODE, t.GB_INCLUDED;

    v_rows := SQL%ROWCOUNT;
    COMMIT;

    DWH_CORE.PKG_LOG.P_END(c_process, TO_CHAR(v_date, 'YYYYMMDD'), v_rows);

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DWH_CORE.PKG_LOG.P_END(c_process, TO_CHAR(v_date, 'YYYYMMDD'), 0);
    WHEN OTHERS THEN
        ROLLBACK;
        DWH_CORE.PKG_LOG.P_ERROR(c_process, TO_CHAR(v_date, 'YYYYMMDD'), SQLERRM);
        RAISE;
END SP_LOAD_FACT_TRAFFIC;
/
