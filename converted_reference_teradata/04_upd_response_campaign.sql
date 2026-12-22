-- VOLATILE TABLE -> subquery in the USING clause (or a TEMPORARY VIEW if it runs in the same session).
-- UPDATE ... FROM + INSERT ... NOT EXISTS -> a single MERGE (atomic).
-- NULLIFZERO -> nullif(,0). COLLECT STATISTICS / volatile DROP -> removed.
MERGE INTO dwh_migration.edw_mkt.response_campaign r
USING (
  SELECT k.campaign_id,
         k.customer_id,
         k.channel,
         k.contact_date,
         coalesce(k.response, '?')   AS response_flag,
         nullif(k.sales_amount, 0)   AS sales_amount
  FROM dwh_migration.edw_stg.campaign_contact k
  JOIN dwh_migration.edw_stg.campaign c ON c.campaign_id = k.campaign_id
  WHERE k.contact_date <= DATE'2026-10-31'
) v
  ON r.campaign_id = v.campaign_id AND r.customer_id = v.customer_id
WHEN MATCHED AND (r.response_flag <> v.response_flag OR r.response_flag IS NULL) THEN UPDATE SET
  response_flag = v.response_flag,
  sales_amount = v.sales_amount,
  updated_date = DATE'2026-10-31'
WHEN NOT MATCHED THEN INSERT
  (campaign_id, customer_id, channel, contact_date, response_flag, sales_amount, updated_date)
  VALUES (v.campaign_id, v.customer_id, v.channel, v.contact_date, v.response_flag, v.sales_amount, DATE'2026-10-31');
