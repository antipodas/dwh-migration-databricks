-- Lateral aliases (RESPONSES / CONTACTS / SALES reused in the same SELECT): Databricks supports them,
-- BUT not combined with GROUP BY ALL (UNSUPPORTED_FEATURE.LATERAL_COLUMN_ALIAS_IN_GROUP_BY): explicit GROUP BY.
-- NULLIFZERO -> nullif(,0). ZEROIFNULL -> coalesce(,0).
CREATE OR REPLACE VIEW dwh_migration.edw_mkt.v_kpi_campaigns AS
SELECT c.campaign_id,
       c.campaign_name,
       c.channel,
       c.total_cost,
       COUNT(r.customer_id)                                        AS contacts,
       SUM(CASE WHEN r.response_flag = 'Y' THEN 1 ELSE 0 END)      AS responses,
       CAST(responses AS DECIMAL(9,4)) / nullif(contacts, 0)       AS response_rate,
       coalesce(SUM(r.sales_amount), 0)                            AS sales,
       (sales - c.total_cost) / nullif(c.total_cost, 0)            AS roi
FROM dwh_migration.edw_stg.campaign c
LEFT JOIN dwh_migration.edw_mkt.response_campaign r ON r.campaign_id = c.campaign_id
GROUP BY c.campaign_id, c.campaign_name, c.channel, c.total_cost;

CREATE OR REPLACE VIEW dwh_migration.edw_mkt.v_top_campaigns_channel AS
SELECT channel, campaign_id, campaign_name, roi,
       rank() OVER (PARTITION BY channel ORDER BY roi DESC) AS ranking
FROM dwh_migration.edw_mkt.v_kpi_campaigns
QUALIFY rank() OVER (PARTITION BY channel ORDER BY roi DESC) <= 2;
