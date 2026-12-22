-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DDL for the CORE and MART layers (Oracle 19c)
-- =====================================================================
-- BILLING DWH - DDL for the CORE and MART layers (Oracle 19c)
-- Author: Corporate BI Team   Date: 2014-03-11   Last mod: 2023-06-02
-- The staging tables (DWH_STG.*) are loaded by the ingestion ETL (ODI).
-- =====================================================================

-- Sequence replaced by the identity column dim_customer.sk_customer.
-- TODO: manual review required: confirm that seq_dim_customer has no external consumers before retiring it.

-- Oracle types, sequence, names and physical storage adapted to Delta on Unity Catalog.
-- TODO: manual review required: confirm the identity strategy for the surrogate key; it blocks concurrent writes and can create gaps.
-- TODO: manual review required: confirm that valid_from is a business date without a time component before using DATE and CURRENT_DATE.
-- NOTE: DEFAULT clauses require the Delta feature allowColumnDefaults.
CREATE TABLE IF NOT EXISTS dwh_migration.dwh_core.dim_customer (
    sk_customer             BIGINT          GENERATED ALWAYS AS IDENTITY NOT NULL,
    customer_id             BIGINT          NOT NULL,
    tax_id                  STRING,
    name                    STRING,
    segment                 STRING,
    province                STRING,
    parent_customer_id      BIGINT,
    signup_date             DATE,
    valid_from              DATE            DEFAULT CURRENT_DATE NOT NULL,
    valid_to                DATE            DEFAULT DATE '9999-12-31',
    is_current              STRING          DEFAULT 'Y',
    attributes_hash         STRING,
    CONSTRAINT pk_dim_customer PRIMARY KEY (sk_customer) NOT ENFORCED
)
TBLPROPERTIES ('delta.feature.allowColumnDefaults' = 'supported');

-- Bitmap index ix_dim_customer_seg removed; Delta uses data skipping and can be tuned manually by segment.
-- Index ix_dim_customer_id removed; use liquid clustering or Z-ORDER on customer_id and is_current if the query pattern justifies it.

-- Oracle types, names and physical storage adapted to Delta on Unity Catalog.
-- RANGE/INTERVAL partitioning replaced by liquid clustering on traffic_date; the interval scheme did not limit the date domain.
-- TODO: manual review required: verify that traffic_date contains only days without a time part before keeping the DATE type.
-- TODO: manual review required: verify that TIMESTAMP is the intended type for load_date and its DEFAULT CURRENT_TIMESTAMP.
-- NOTE: DEFAULT clauses require the Delta feature allowColumnDefaults.
CREATE TABLE IF NOT EXISTS dwh_migration.dwh_core.fact_daily_traffic (
    traffic_date            DATE            NOT NULL,
    line_id                 BIGINT          NOT NULL,
    customer_id             BIGINT          NOT NULL,
    tariff_code             STRING,
    voice_minutes           DECIMAL(12,2)   DEFAULT 0,
    data_mb                 DECIMAL(14,3)   DEFAULT 0,
    sms_count               INT             DEFAULT 0,
    roaming_minutes         DECIMAL(12,2)   DEFAULT 0,
    out_of_bundle_amount    DECIMAL(12,4)   DEFAULT 0,
    pct_data_bundle_used    DECIMAL(6,2),
    load_date               TIMESTAMP       DEFAULT CURRENT_TIMESTAMP
)
CLUSTER BY (traffic_date)
TBLPROPERTIES ('delta.feature.allowColumnDefaults' = 'supported');

-- Oracle types, names and physical storage adapted to Delta on Unity Catalog.
-- AUTOMATIC LIST partitioning replaced by liquid clustering; being automatic, it did not limit the period domain.
-- TODO: manual review required: verify that TIMESTAMP is the intended type for load_date and its DEFAULT CURRENT_TIMESTAMP.
-- NOTE: The DEFAULT clause requires the Delta feature allowColumnDefaults.
CREATE TABLE IF NOT EXISTS dwh_migration.dwh_core.fact_monthly_billing (
    period                  STRING          NOT NULL,
    customer_id             BIGINT          NOT NULL,
    segment                 STRING,
    active_lines            INT,
    base_amount             DECIMAL(14,2),
    total_amount            DECIMAL(14,2),
    unpaid_amount           DECIMAL(14,2),
    arpu                    DECIMAL(12,2),
    tenure_months           INT,
    load_date               TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_fact_monthly_billing PRIMARY KEY (period, customer_id) NOT ENFORCED
)
CLUSTER BY (period)
TBLPROPERTIES ('delta.feature.allowColumnDefaults' = 'supported');

-- Oracle types, names and physical storage adapted to Delta on Unity Catalog.
-- TODO: manual review required: confirm the identity strategy; it blocks concurrent writes and can create gaps.
-- assumption: the time zone offset of SYSTIMESTAMP is not kept because DBSQL TIMESTAMP does not store an offset per value.
-- NOTE: The DEFAULT clause requires the Delta feature allowColumnDefaults.
CREATE TABLE IF NOT EXISTS dwh_migration.dwh_core.process_log (
    run_id                  BIGINT          GENERATED ALWAYS AS IDENTITY,
    process                 STRING,
    step                    STRING,
    status                  STRING,
    rows_affected           BIGINT,
    message                 STRING,
    logged_at               TIMESTAMP       DEFAULT CURRENT_TIMESTAMP
)
TBLPROPERTIES ('delta.feature.allowColumnDefaults' = 'supported');

-- Oracle types, names and physical storage adapted to Delta on Unity Catalog.
-- TODO: manual review required: verify that TIMESTAMP is the intended type for load_date and its DEFAULT CURRENT_TIMESTAMP.
-- NOTE: The DEFAULT clause requires the Delta feature allowColumnDefaults.
CREATE TABLE IF NOT EXISTS dwh_migration.dwh_mart.mart_arpu_segment (
    period                  STRING,
    segment                 STRING,
    province                STRING,
    num_customers           BIGINT,
    total_revenue           DECIMAL(16,2),
    avg_arpu                DECIMAL(12,2),
    revenue_share_pct       DECIMAL(6,2),
    arpu_mom_change_pct     DECIMAL(8,2),
    load_date               TIMESTAMP       DEFAULT CURRENT_TIMESTAMP
)
TBLPROPERTIES ('delta.feature.allowColumnDefaults' = 'supported');

-- Oracle types, names, primary key and physical storage adapted to Delta on Unity Catalog.
-- TODO: manual review required: verify that calc_date contains only days without a time part before keeping the DATE type.
CREATE TABLE IF NOT EXISTS dwh_migration.dwh_mart.mart_churn_risk (
    customer_id             BIGINT          NOT NULL,
    segment                 STRING,
    province                STRING,
    last_month_arpu         DECIMAL(12,2),
    usage_change_pct        DECIMAL(8,2),
    incidents_90d           INT,
    porting_count           INT,
    target_operators        STRING,
    risk_score              DECIMAL(5,2),
    risk_level              STRING,
    province_rank          INT,
    calc_date               DATE,
    CONSTRAINT pk_mart_churn_risk PRIMARY KEY (customer_id) NOT ENFORCED
);

-- TODO UC GRANT: grant SELECT on dwh_migration.dwh_mart.mart_arpu_segment to the principal that replaces role_bi_read.
-- TODO UC GRANT: grant SELECT on dwh_migration.dwh_mart.mart_churn_risk to the principal that replaces role_bi_read.
