-- Monthly marketing chain with the converted Teradata code (replaces monthly_marketing_chain.btq).
-- In production: Lakeflow Job with 3 tasks (usage -> campaigns -> segmentation) + alert if the segmentation comes out empty.
CALL dwh_migration.edw_mkt.m_load_usage_monthly('202609');
CALL dwh_migration.edw_mkt.m_load_usage_monthly('202610');
CALL dwh_migration.edw_mkt.sp_value_segmentation('202609');
SELECT process, period, status, rows FROM dwh_migration.edw_mkt.load_log ORDER BY log_ts;
