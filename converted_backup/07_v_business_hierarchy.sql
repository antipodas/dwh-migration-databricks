-- Migrated from Oracle (billing DWH) with Genie Migrate
-- Original object: DWH_MART.V_BUSINESS_HIERARCHY
-- =====================================================================
-- V_BUSINESS_HIERARCHY: account tree for Business accounts
-- (group -> subsidiaries -> sites) based on PARENT_CUSTOMER_ID
-- =====================================================================

-- TODO: manual review required: CONNECT BY hierarchy translated to WITH RECURSIVE; verify LEVEL, CONNECT_BY_ROOT, SYS_CONNECT_BY_PATH, CONNECT_BY_ISLEAF, NOCYCLE, and ORDER SIBLINGS BY behavior.
-- Oracle CONNECT BY NOCYCLE is replaced by an explicit visited-ID array, and sibling order is represented by a hierarchical sort path.
-- Oracle two-part object names are replaced with Unity Catalog three-part names, and identifiers are normalized to lowercase snake_case.
-- Oracle NULL-swallowing concatenation is replaced with concat_ws/coalesce.
CREATE OR REPLACE VIEW dwh_migration.dwh_mart.v_business_hierarchy AS
WITH RECURSIVE hierarchy AS (
    SELECT
        dc.customer_id AS group_id,
        dc.name AS group_name,
        dc.customer_id,
        dc.name,
        dc.parent_customer_id,
        1 AS level,
        array(dc.customer_id) AS visited_ids,
        concat('/', coalesce(cast(dc.customer_id AS STRING), '')) AS path,
        array(named_struct(
            'is_null', dc.name IS NULL,
            'value', coalesce(dc.name, '')
        )) AS sort_path
    FROM dwh_migration.dwh_core.dim_customer AS dc
    WHERE dc.parent_customer_id IS NULL
      AND dc.segment = 'ENTERPRISE'
      AND dc.is_current = 'Y'

    UNION ALL

    SELECT
        j.group_id,
        j.group_name,
        dc.customer_id,
        dc.name,
        dc.parent_customer_id,
        j.level + 1 AS level,
        concat(j.visited_ids, array(dc.customer_id)) AS visited_ids,
        concat(j.path, '/', coalesce(cast(dc.customer_id AS STRING), '')) AS path,
        concat(
            j.sort_path,
            array(named_struct(
                'is_null', dc.name IS NULL,
                'value', coalesce(dc.name, '')
            ))
        ) AS sort_path
    FROM dwh_migration.dwh_core.dim_customer AS dc
    INNER JOIN hierarchy AS j
        ON j.customer_id = dc.parent_customer_id
    WHERE dc.is_current = 'Y'
      AND NOT array_contains(j.visited_ids, dc.customer_id)
)
SELECT
    j.group_id,
    j.group_name,
    j.customer_id,
    j.name,
    j.parent_customer_id,
    j.level,
    concat_ws('', lpad(' ', 2 * (j.level - 1)), j.name) AS indented_name,
    j.path,
    CASE
        WHEN EXISTS (
            SELECT 1
            FROM dwh_migration.dwh_core.dim_customer AS child
            WHERE child.parent_customer_id = j.customer_id
              AND child.is_current = 'Y'
              AND NOT array_contains(j.visited_ids, child.customer_id)
        ) THEN 0
        ELSE 1
    END AS is_leaf,
    dc.segment,
    dc.province
FROM hierarchy AS j
INNER JOIN dwh_migration.dwh_core.dim_customer AS dc
    ON dc.customer_id = j.customer_id
   AND dc.is_current = 'Y'
ORDER BY j.sort_path;
