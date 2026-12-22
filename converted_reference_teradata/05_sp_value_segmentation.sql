-- QUANTILE(10, x) (legacy Teradata, 0..9 ascending) -> ntile(10) OVER (ORDER BY x) - 1.
-- ACTIVITY_COUNT -> num_inserted_rows of the statement (GET DIAGNOSTICS). EXIT HANDLER is supported.
CREATE OR REPLACE PROCEDURE dwh_migration.edw_mkt.sp_value_segmentation(IN p_period STRING)
LANGUAGE SQL
SQL SECURITY INVOKER
AS BEGIN
  DECLARE v_rows INT DEFAULT 0;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    INSERT INTO dwh_migration.edw_mkt.load_log (process, period, status, rows, message)
    VALUES ('SP_VALUE_SEGMENTATION', p_period, 'ERROR', 0, 'Segmentation error');
  END;

  DELETE FROM dwh_migration.edw_mkt.segment_value WHERE period = p_period;

  INSERT INTO dwh_migration.edw_mkt.segment_value
  WITH f AS (
    SELECT customer_id, SUM(total_amount) AS billing_amount
    FROM dwh_migration.edw_stg.invoice
    WHERE period = p_period
    GROUP BY customer_id
  ),
  q AS (
    SELECT c.customer_id, c.segment, c.province, f.billing_amount,
           ntile(10) OVER (ORDER BY f.billing_amount) - 1 AS quantile_10
    FROM dwh_migration.edw_mkt.v_current_customer c
    JOIN f ON f.customer_id = c.customer_id
  )
  SELECT p_period, customer_id, segment, province, billing_amount,
         quantile_10 + 1,
         CASE WHEN quantile_10 >= 8 THEN 'HIGH' WHEN quantile_10 >= 4 THEN 'MEDIUM' ELSE 'LOW' END
  FROM q;

  SET v_rows = (SELECT COUNT(*) FROM dwh_migration.edw_mkt.segment_value WHERE period = p_period);

  INSERT INTO dwh_migration.edw_mkt.load_log (process, period, status, rows, message)
  VALUES ('SP_VALUE_SEGMENTATION', p_period, 'OK', v_rows, 'Value deciles');
END;
