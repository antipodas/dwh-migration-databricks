-- =====================================================================
-- V_BUSINESS_HIERARCHY: account tree for Enterprise customers
-- (group -> subsidiaries -> sites) starting from PARENT_CUSTOMER_ID
-- =====================================================================

CREATE OR REPLACE VIEW DWH_MART.V_BUSINESS_HIERARCHY AS
SELECT
    CONNECT_BY_ROOT dc.CUSTOMER_ID                      AS GROUP_ID,
    CONNECT_BY_ROOT dc.NAME                             AS GROUP_NAME,
    dc.CUSTOMER_ID,
    dc.NAME,
    dc.PARENT_CUSTOMER_ID,
    LEVEL                                              AS LEVEL,
    LPAD(' ', 2 * (LEVEL - 1)) || dc.NAME              AS INDENTED_NAME,
    SYS_CONNECT_BY_PATH(dc.CUSTOMER_ID, '/')           AS PATH,
    CONNECT_BY_ISLEAF                                  AS IS_LEAF,
    dc.SEGMENT,
    dc.PROVINCE
FROM DWH_CORE.DIM_CUSTOMER dc
WHERE dc.IS_CURRENT = 'Y'
START WITH dc.PARENT_CUSTOMER_ID IS NULL
       AND dc.SEGMENT = 'ENTERPRISE'
       AND dc.IS_CURRENT = 'Y'
CONNECT BY NOCYCLE PRIOR dc.CUSTOMER_ID = dc.PARENT_CUSTOMER_ID
       AND dc.IS_CURRENT = 'Y'
ORDER SIBLINGS BY dc.NAME;
