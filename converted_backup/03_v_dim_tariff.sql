-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DWH_CORE.V_DIM_TARIFF
-- =====================================================================
-- V_DIM_TARIFF: tariff dimension with derived attributes for BI
-- =====================================================================

-- Three-part Unity Catalog names and lowercase identifiers are applied.
-- NLS-dependent numeric TO_CHAR is replaced by a fixed format, separator swap and currency suffix.
-- TRUNC(SYSDATE, 'MM') and ADD_MONTHS are replaced by DATE_TRUNC and TIMESTAMPADD.
CREATE OR REPLACE VIEW dwh_migration.dwh_core.v_dim_tariff AS
SELECT
    t.tariff_code,
    initcap(t.tariff_desc) AS tariff_desc,
    t.family,
    decode(
        t.family,
        'Fusion', 'CONVERGENT',
        'Pack', 'CONVERGENT',
        'Business', 'B2B',
        'MOBILE_ONLY'
    ) AS offer_type,
    t.monthly_fee,
    nvl(t.gb_included, 0) AS gb_included,
    nvl(t.min_included, 0) AS min_included,
    CASE
        WHEN t.gb_included IS NULL OR t.gb_included >= 999 THEN 'UNLIMITED'
        WHEN t.gb_included >= 50 THEN 'HIGH'
        WHEN t.gb_included >= 10 THEN 'MEDIUM'
        ELSE 'BASIC'
    END AS data_tier,
    round(t.monthly_fee / nullif(nvl(t.gb_included, 0), 0), 2) AS eur_per_gb,
    concat(translate(format_number(t.monthly_fee, 2), ',.', '.,'), '€') AS fee_text
FROM dwh_migration.dwh_stg.stg_tariffs AS t
WHERE t.commercial_end_date IS NULL
   OR t.commercial_end_date > timestampadd(MONTH, -24, date_trunc('MONTH', current_timestamp()));
