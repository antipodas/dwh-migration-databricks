-- =====================================================================
-- Runs the DWH chain with the code converted by Genie Migrate
-- (equivalent to what PKG_ORCHESTRATION + DBMS_SCHEDULER used to do).
-- Prerequisite: deploy converted_backup/01..09 first, in order.
-- =====================================================================

CALL dwh_migration.dwh_core.sp_load_dim_customer();

BEGIN
  DECLARE d DATE DEFAULT DATE'2026-08-30';
  WHILE d <= DATE'2026-10-28' DO
    CALL dwh_migration.dwh_core.sp_load_fact_traffic(d);
    SET d = d + INTERVAL 1 DAY;
  END WHILE;
END;

CALL dwh_migration.dwh_core.pkg_billing_p_load_monthly_fact('202607');
CALL dwh_migration.dwh_core.pkg_billing_p_load_monthly_fact('202608');
CALL dwh_migration.dwh_core.pkg_billing_p_load_monthly_fact('202609');

CALL dwh_migration.dwh_mart.sp_mart_arpu_segment('202608');
CALL dwh_migration.dwh_mart.sp_mart_arpu_segment('202609');

CALL dwh_migration.dwh_mart.sp_mart_churn_risk(DATE'2026-10-29');

SELECT process, status, COUNT(*) AS steps, SUM(rows_affected) AS rows
FROM dwh_migration.dwh_core.process_log
GROUP BY process, status
ORDER BY process, status;
