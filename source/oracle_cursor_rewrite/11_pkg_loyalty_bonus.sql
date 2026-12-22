-- =====================================================================
-- PKG_BONUS: monthly recalculation of loyalty / retention bonuses
-- Old-school style: row-by-row cursor, SELECT INTO per customer,
-- UPDATE + SQL%ROWCOUNT + INSERT, COMMIT every 500 rows.
-- Takes ~40 min in production with 3.8 M customers (operational figure).
-- =====================================================================
CREATE OR REPLACE PACKAGE BODY DWH_CORE.PKG_BONUS AS

    PROCEDURE P_RECALC_BONUS (p_period IN VARCHAR2) IS
        v_month_end DATE := LAST_DAY(TO_DATE(p_period || '01', 'YYYYMMDD'));
        v_months    NUMBER;
        v_billed    NUMBER(12,2);
        v_incidents PLS_INTEGER;
        v_porting   PLS_INTEGER;
        v_bonus     NUMBER(8,2);
        v_reason    VARCHAR2(40);
        v_cnt       PLS_INTEGER := 0;

        CURSOR c_cust IS
            SELECT CUSTOMER_ID, SIGNUP_DATE, SEGMENT
            FROM DWH_CORE.DIM_CUSTOMER
            WHERE IS_CURRENT = 'Y'
              AND SEGMENT IN ('RESIDENTIAL', 'SME')
            ORDER BY CUSTOMER_ID;
    BEGIN
        DWH_CORE.PKG_LOG.P_START('PKG_BONUS.P_RECALC_BONUS', p_period);

        FOR r IN c_cust LOOP
            v_months := TRUNC(MONTHS_BETWEEN(v_month_end, r.SIGNUP_DATE));

            BEGIN
                SELECT NVL(SUM(TOTAL_AMOUNT), 0) INTO v_billed
                FROM DWH_STG.STG_INVOICES
                WHERE CUSTOMER_ID = r.CUSTOMER_ID AND PERIOD = p_period;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN v_billed := 0;
            END;

            SELECT COUNT(*) INTO v_incidents
            FROM DWH_STG.STG_INCIDENTS
            WHERE CUSTOMER_ID = r.CUSTOMER_ID
              AND OPENED_AT >= v_month_end - 90;

            SELECT COUNT(*) INTO v_porting
            FROM DWH_STG.STG_PORTING p, DWH_STG.STG_LINES l
            WHERE p.LINE_ID = l.LINE_ID
              AND l.CUSTOMER_ID = r.CUSTOMER_ID
              AND p.STATUS = 'REQUESTED';

            IF v_porting > 0 THEN
                v_bonus := 20;  v_reason := 'RETENTION_PORTABILITY';
            ELSIF v_months >= 60 AND v_incidents >= 3 THEN
                v_bonus := LEAST(ROUND(v_billed * 0.10, 2), 15);  v_reason := 'INCIDENT_COMPENSATION';
            ELSIF v_months >= 120 THEN
                v_bonus := 5;   v_reason := 'LOYALTY_10_YEARS';
            ELSE
                v_bonus := 0;
            END IF;

            IF v_bonus > 0 THEN
                UPDATE DWH_CORE.LOYALTY_BONUS
                   SET BONUS_EUR = v_bonus, REASON = v_reason, CALC_DATE = SYSDATE
                 WHERE CUSTOMER_ID = r.CUSTOMER_ID AND PERIOD = p_period;

                IF SQL%ROWCOUNT = 0 THEN
                    INSERT INTO DWH_CORE.LOYALTY_BONUS (PERIOD, CUSTOMER_ID, BONUS_EUR, REASON, CALC_DATE)
                    VALUES (p_period, r.CUSTOMER_ID, v_bonus, v_reason, SYSDATE);
                END IF;

                v_cnt := v_cnt + 1;
                IF MOD(v_cnt, 500) = 0 THEN
                    COMMIT;
                END IF;
            END IF;
        END LOOP;

        COMMIT;
        DWH_CORE.PKG_LOG.P_END('PKG_BONUS.P_RECALC_BONUS', p_period, v_cnt);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            DWH_CORE.PKG_LOG.P_ERROR('PKG_BONUS.P_RECALC_BONUS', p_period, SQLERRM);
            RAISE;
    END P_RECALC_BONUS;

END PKG_BONUS;
/
