CREATE TABLE IF NOT EXISTS dwh_migration.dwh_core.loyalty_bonus (
  period STRING NOT NULL, customer_id BIGINT NOT NULL, bonus_eur DECIMAL(8,2), reason STRING, calc_date TIMESTAMP)
CLUSTER BY (period, customer_id);
CREATE TABLE IF NOT EXISTS dwh_migration.dwh_core.loyalty_bonus_literal (
  period STRING NOT NULL, customer_id BIGINT NOT NULL, bonus_eur DECIMAL(8,2), reason STRING, calc_date TIMESTAMP)
CLUSTER BY (period, customer_id);
