-- LOCKING ROW FOR ACCESS -> not needed (Delta snapshot isolation).
-- QUALIFY is supported as is. INDEX() -> instr(). (date_col (FORMAT 'YYYY')) (CHAR(4)) -> date_format(). 'B' is the company tax ID prefix (Spanish CIF format), kept as data.
CREATE OR REPLACE VIEW dwh_migration.edw_mkt.v_current_customer AS
SELECT
  h.customer_id,
  trim(h.tax_id)                                           AS tax_id,
  trim(h.name)                                             AS name,
  h.segment_code                                           AS segment,
  CASE WHEN instr(h.tax_id, 'B') = 1 THEN 'COMPANY_TAX_ID' ELSE 'PERSONAL_TAX_ID' END AS tax_doc_type,
  coalesce(h.province, 'UNKNOWN')                          AS province,
  h.signup_date,
  CAST(months_between(DATE'2026-10-31', h.signup_date) AS INT) AS tenure_months,
  date_format(h.signup_date, 'yyyy')                       AS signup_year,
  h.load_date
FROM dwh_migration.edw_stg.customer_hist h
QUALIFY row_number() OVER (PARTITION BY h.customer_id ORDER BY h.load_date DESC) = 1;
