/* Current customer view: latest version of each customer in the history.
   Used by all marketing processes. */
REPLACE VIEW EDW_MKT.V_CURRENT_CUSTOMER AS
LOCKING ROW FOR ACCESS
SEL
    H.CUSTOMER_ID,
    TRIM(BOTH FROM H.TAX_ID)                               AS TAX_ID,
    TRIM(H.NAME)                                           AS NAME,
    H.SEGMENT_CODE                                         AS SEGMENT,
    CASE WHEN INDEX(H.TAX_ID, 'B') = 1 THEN 'COMPANY_TAX_ID' ELSE 'PERSONAL_TAX_ID' END AS TAX_DOC_TYPE, -- 'B' = Spanish company tax-ID prefix (data format, kept)
    COALESCE(H.PROVINCE, 'UNKNOWN')                        AS PROVINCE,
    H.SIGNUP_DATE,
    CAST(MONTHS_BETWEEN(DATE '2026-10-31', H.SIGNUP_DATE) AS INTEGER) AS TENURE_MONTHS,
    (H.SIGNUP_DATE (FORMAT 'YYYY')) (CHAR(4))               AS SIGNUP_YEAR,
    H.LOAD_DATE
FROM EDW_STG.CUSTOMER_HIST H
QUALIFY ROW_NUMBER() OVER (PARTITION BY H.CUSTOMER_ID ORDER BY H.LOAD_DATE DESC) = 1;
