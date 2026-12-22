-- MACRO -> PROCEDURE (LANGUAGE SQL). :P_PERIOD -> parameter. ZEROIFNULL -> coalesce(,0).
-- CAST(... AS DATE FORMAT 'YYYYMMDD') -> to_date(, 'yyyyMMdd'). ADD_MONTHS(x,1) - 1 -> date_sub(add_months(x,1),1).
CREATE OR REPLACE PROCEDURE dwh_migration.edw_mkt.m_load_usage_monthly(IN p_period STRING)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
  DECLARE v_start DATE DEFAULT to_date(p_period || '01', 'yyyyMMdd');

  DELETE FROM dwh_migration.edw_mkt.usage_monthly WHERE period = p_period;

  INSERT INTO dwh_migration.edw_mkt.usage_monthly
    (period, period_date, customer_id, segment, days_with_usage, data_gb, voice_minutes, sms_count, extra_amount, flag_heavy_user)
  SELECT
    p_period,
    v_start,
    u.customer_id,
    c.segment,
    COUNT(DISTINCT u.usage_date),
    coalesce(SUM(u.data_mb), 0) / 1024,
    coalesce(SUM(u.voice_minutes), 0),
    coalesce(SUM(u.sms_count), 0),
    CAST(coalesce(SUM(u.extra_amount), 0) AS DECIMAL(12,2)),
    CASE WHEN SUM(u.data_mb) / 1024 > 20 THEN 1 ELSE 0 END
  FROM dwh_migration.edw_stg.daily_usage u
  JOIN dwh_migration.edw_mkt.v_current_customer c ON c.customer_id = u.customer_id
  WHERE u.usage_date BETWEEN v_start AND date_sub(add_months(v_start, 1), 1)
  GROUP BY ALL;

  INSERT INTO dwh_migration.edw_mkt.load_log (process, period, status, rows, message)
  SELECT 'M_LOAD_USAGE_MONTHLY', p_period, 'OK', COUNT(*), 'Monthly usage load'
  FROM dwh_migration.edw_mkt.usage_monthly WHERE period = p_period;
END;
