-- =====================================================================
-- V_DIM_TARIFF: tariff dimension with derived attributes for BI
-- =====================================================================

CREATE OR REPLACE VIEW DWH_CORE.V_DIM_TARIFF AS
SELECT
    t.TARIFF_CODE,
    INITCAP(t.TARIFF_DESC)                                       AS TARIFF_DESC,
    t.FAMILY,
    DECODE(t.FAMILY, 'Fusion',     'CONVERGENT',
                      'Pack', 'CONVERGENT',
                      'Business',   'B2B',
                                    'MOBILE_ONLY')                AS OFFER_TYPE,
    t.MONTHLY_FEE,
    NVL(t.GB_INCLUDED, 0)                                        AS GB_INCLUDED,
    NVL(t.MIN_INCLUDED, 0)                                       AS MIN_INCLUDED,
    CASE
        WHEN t.GB_INCLUDED IS NULL OR t.GB_INCLUDED >= 999 THEN 'UNLIMITED'
        WHEN t.GB_INCLUDED >= 50                            THEN 'HIGH'
        WHEN t.GB_INCLUDED >= 10                            THEN 'MEDIUM'
        ELSE                                                      'BASIC'
    END                                                          AS DATA_TIER,
    ROUND(t.MONTHLY_FEE / NULLIF(NVL(t.GB_INCLUDED, 0), 0), 2) AS EUR_PER_GB,
    TO_CHAR(t.MONTHLY_FEE, 'FM9G990D00L', 'NLS_NUMERIC_CHARACTERS='',.'' NLS_CURRENCY=''€''') AS FEE_TEXT
FROM DWH_STG.STG_TARIFFS t
WHERE t.COMMERCIAL_END_DATE IS NULL
   OR t.COMMERCIAL_END_DATE > ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -24);
