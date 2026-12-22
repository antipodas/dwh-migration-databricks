-- =====================================================================
-- SP_LOAD_DIM_CUSTOMER: SCD type 2 load of the customer dimension
-- Detects changes in segment / province / name / parent customer
-- by comparing an attributes hash against the current version.
-- =====================================================================

CREATE OR REPLACE PROCEDURE DWH_CORE.SP_LOAD_DIM_CUSTOMER AS
    c_process   CONSTANT VARCHAR2(50) := 'SP_LOAD_DIM_CUSTOMER';
    v_closed    NUMBER := 0;
    v_new       NUMBER := 0;
    v_today     DATE   := TRUNC(SYSDATE);
BEGIN
    DWH_CORE.PKG_LOG.P_START(c_process, 'CLOSE_VERSIONS');

    -- 1) Close current versions whose attributes have changed
    MERGE INTO DWH_CORE.DIM_CUSTOMER d
    USING (
        SELECT s.CUSTOMER_ID,
               STANDARD_HASH(NVL(s.NAME,'#') || '|' || NVL(s.SEGMENT,'#') || '|' ||
                             NVL(s.PROVINCE,'#') || '|' || NVL(TO_CHAR(s.PARENT_CUSTOMER_ID),'#'), 'SHA256') AS NEW_HASH
        FROM DWH_STG.STG_CUSTOMERS s
    ) src
    ON (d.CUSTOMER_ID = src.CUSTOMER_ID AND d.IS_CURRENT = 'Y')
    WHEN MATCHED THEN UPDATE
        SET d.VALID_TO          = v_today - 1,
            d.IS_CURRENT        = 'N'
        WHERE d.ATTRIBUTES_HASH <> RAWTOHEX(src.NEW_HASH);

    v_closed := SQL%ROWCOUNT;
    DWH_CORE.PKG_LOG.P_END(c_process, 'CLOSE_VERSIONS', v_closed);

    -- 2) Insert new versions (new or changed customers)
    DWH_CORE.PKG_LOG.P_START(c_process, 'NEW_VERSIONS');

    INSERT INTO DWH_CORE.DIM_CUSTOMER
        (SK_CUSTOMER, CUSTOMER_ID, TAX_ID, NAME, SEGMENT, PROVINCE, PARENT_CUSTOMER_ID,
         SIGNUP_DATE, VALID_FROM, VALID_TO, IS_CURRENT, ATTRIBUTES_HASH)
    SELECT DWH_CORE.SEQ_DIM_CUSTOMER.NEXTVAL,
           s.CUSTOMER_ID,
           UPPER(TRIM(s.TAX_ID)),
           s.NAME,
           DECODE(s.SEGMENT, 'RES', 'RESIDENTIAL', 'SME', 'SME', 'ENT', 'ENTERPRISE', s.SEGMENT),
           NVL(s.PROVINCE, 'UNKNOWN'),
           s.PARENT_CUSTOMER_ID,
           s.SIGNUP_DATE,
           v_today,
           TO_DATE('31/12/9999', 'DD/MM/YYYY'),
           'Y',
           RAWTOHEX(STANDARD_HASH(NVL(s.NAME,'#') || '|' || NVL(s.SEGMENT,'#') || '|' ||
                                  NVL(s.PROVINCE,'#') || '|' || NVL(TO_CHAR(s.PARENT_CUSTOMER_ID),'#'), 'SHA256'))
    FROM DWH_STG.STG_CUSTOMERS s
    WHERE NOT EXISTS (
        SELECT 1
        FROM DWH_CORE.DIM_CUSTOMER d
        WHERE d.CUSTOMER_ID = s.CUSTOMER_ID
          AND d.IS_CURRENT  = 'Y'
    );

    v_new := SQL%ROWCOUNT;
    DWH_CORE.PKG_LOG.P_END(c_process, 'NEW_VERSIONS', v_new);

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('DIM_CUSTOMER -> closed: ' || v_closed || ' / new: ' || v_new);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DWH_CORE.PKG_LOG.P_ERROR(c_process, 'GENERAL', SQLERRM);
        RAISE;
END SP_LOAD_DIM_CUSTOMER;
/
