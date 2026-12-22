---
name: migration-oracle
description: "Rules to convert the billing DWH from Oracle PL/SQL (DWH_STG, DWH_CORE and DWH_MART schemas) and its T-SQL replicas (stg.*) to Databricks SQL, targeting the dwh_migration catalog in Unity Catalog. Apply ONLY when the source code is Oracle or T-SQL from this DWH, in a Migration Project or with Genie Code. Includes the mandatory pattern for rewriting row-by-row cursors as set-based SQL."
---

# Migration rules: billing DWH (Oracle PL/SQL) -> Databricks SQL

ALWAYS apply these rules when converting Oracle PL/SQL (or T-SQL) code from the billing DWH.
For Teradata code use the `migration-teradata` skill, not this one.

## 1. Names and Unity Catalog
- Always use three-part names in the `dwh_migration` catalog:
  - `DWH_STG.<table>`  -> `dwh_migration.dwh_stg.<table>`
  - `DWH_CORE.<object>` -> `dwh_migration.dwh_core.<object>`
  - `DWH_MART.<object>` -> `dwh_migration.dwh_mart.<object>`
  - T-SQL `stg.<Table>` -> `dwh_migration.dwh_stg.stg_<table in snake_case>` (e.g. `stg.Cdr` -> `stg_cdr`, column `LineId` -> `line_id`).
- All identifiers (tables, columns, procedures) in lowercase snake_case, no quotes.

## 2. Data types
- `NUMBER(p,0)` with p <= 9 -> `INT`; with p between 10 and 18 -> `BIGINT`. `NUMBER(p,s)` -> `DECIMAL(p,s)`.
- `VARCHAR2`, `NVARCHAR2`, `CHAR`, `CLOB` -> `STRING`.
- Oracle `DATE`: if the column holds a day (`traffic_date`, `signup_date`, `disconnect_date`, `valid_from`, `valid_to`, `issue_date`, `request_date`, `calc_date`) -> `DATE`; if it holds a time (`start_datetime`, `opened_at`, `closed_at`, `load_date`) -> `TIMESTAMP`.

## 3. Physical DDL
- Remove `TABLESPACE`, `COMPRESS`, `PCTFREE`, `STORAGE` and the `GRANT`s to Oracle roles (leave a `-- TODO UC GRANT` comment).
- Replace `PARTITION BY RANGE/LIST/INTERVAL` with `CLUSTER BY (<partition column>)` (liquid clustering).
- Do not create indexes (`CREATE INDEX`, `BITMAP INDEX`): remove the statement and add the column to the `CLUSTER BY` if appropriate.
- Sequences used as surrogate keys are replaced by `BIGINT GENERATED ALWAYS AS IDENTITY` on the table; do not generate `CREATE SEQUENCE` or `NEXTVAL` (omit the column in the INSERT).
- Use `CREATE TABLE IF NOT EXISTS` for tables and `CREATE OR REPLACE VIEW` for views.
- Every target table (`dwh_core`, `dwh_mart`) carries `TBLPROPERTIES ('delta.feature.catalogManaged' = 'supported')`
  (catalog commits): procedures use `BEGIN ATOMIC`, and multi-statement transactions
  can only write to tables with this feature.

## 4. Procedural logic
- PL/SQL procedures and packages become `CREATE OR REPLACE PROCEDURE dwh_migration.<schema>.<name>(...) LANGUAGE SQL SQL SECURITY INVOKER AS BEGIN ... END`. A package becomes one procedure per public procedure, with the package prefix (`pkg_billing_p_load_monthly_fact`). Deterministic functions become Unity Catalog SQL functions (`CREATE OR REPLACE FUNCTION`).
- `DWH_CORE.PKG_LOG.P_START/P_END/P_ERROR` -> `INSERT INTO dwh_migration.dwh_core.process_log (process, step, status, rows_affected, message, logged_at) VALUES (..., current_timestamp())`. No autonomous transaction is needed.
- `STANDARD_HASH(x, 'SHA256')` + `RAWTOHEX` -> `upper(sha2(x, 256))`.
- Cursors with `BULK COLLECT` / `FORALL` -> a single set-based `INSERT ... SELECT` statement.
- **Row-by-row cursors (`FOR r IN c LOOP` with `SELECT INTO` / `UPDATE` per row) are NEVER translated as a loop**
  (`FOR ... DO` in SQL scripting): rewrite the logic as set-based code (CTEs with per-customer aggregates + `LEFT JOIN`
  + `CASE` with the same rules in the same order) and a single `MERGE`. `UPDATE` + `SQL%ROWCOUNT = 0` + `INSERT` -> `MERGE`.
  `COMMIT`s every N rows are removed. If you cannot guarantee equivalence, leave `-- TODO: manual review required`.
- `EXECUTE IMMEDIATE 'TRUNCATE ...'` or `TRUNCATE PARTITION` -> `DELETE FROM ... WHERE <partition filter>` or `TRUNCATE TABLE`.
- Remove `DBMS_OUTPUT.PUT_LINE`. Remove `DBMS_STATS.GATHER_TABLE_STATS` (Predictive Optimization) with a comment.
- `UTL_MAIL` and `DBMS_SCHEDULER` are NOT converted: leave a comment `-- MIGRATED TO LAKEFLOW JOBS: <description>` stating the equivalent schedule and notification (cron schedule + job email notifications).
- Keep the business semantics exact (joins, filters, rounding, `NVL`, `DECODE`), even if the syntax must be rewritten.

## 4.b MANDATORY pattern for row-by-row cursors (Oracle PL/SQL)
If the code walks rows with `CURSOR ... IS SELECT` + `FOR r IN c LOOP` (or `OPEN/FETCH/LOOP`) and, inside, does a
per-row `SELECT ... INTO`, an `IF/ELSIF`, and an `UPDATE` + `SQL%ROWCOUNT = 0` + `INSERT`:
- **Forbidden** to generate `FOR ... DO`, `WHILE`, `REPEAT` or `LOOP` that iterate over table rows.
- Each per-row `SELECT ... INTO` becomes a CTE aggregated by the key (`GROUP BY customer_id`) joined with `LEFT JOIN`.
- Each per-row computed variable (`v_months`, `v_billed`, `v_incidents`...) becomes a computed column (with `coalesce(..., 0)`
  where the original used `NVL` or `COUNT(*)`).
- The `IF/ELSIF/ELSE` becomes `CASE WHEN` **with the same conditions in the same order** (one column for the amount and another for the reason).
- `UPDATE` + `IF SQL%ROWCOUNT = 0 THEN INSERT` becomes a **single `MERGE`** (`WHEN MATCHED THEN UPDATE` / `WHEN NOT MATCHED THEN INSERT`),
  filtering in the `USING` the rows the original did not write (e.g. `WHERE bonus_eur > 0`).
- The `COMMIT`s every N rows and the `ROLLBACK` in `EXCEPTION WHEN OTHERS` are removed: the `MERGE` is already atomic. **Do not use `BEGIN ATOMIC`** if the body is a single `MERGE`.
- `PKG_LOG.P_START/P_END/P_ERROR` may be omitted in this pattern (leave a comment).
- The procedure name follows the package rule: `PKG_BONUS.P_RECALC_BONUS` -> `dwh_migration.dwh_core.pkg_bonus_p_recalc_bonus(IN p_period STRING)`.
- Add a comment `-- Rewritten as set-based (before: row-by-row cursor)` in the header.

Example (schema):
```
-- Oracle
FOR r IN (SELECT customer_id FROM DWH_CORE.DIM_CUSTOMER WHERE IS_CURRENT = 'Y') LOOP
  SELECT NVL(SUM(amount), 0) INTO v_billed FROM DWH_STG.STG_INVOICES WHERE customer_id = r.customer_id AND period = p_period;
  IF v_billed > 100 THEN v_bonus := 10; ELSE v_bonus := 0; END IF;
  IF v_bonus > 0 THEN
    UPDATE DWH_CORE.BONUS SET bonus = v_bonus WHERE customer_id = r.customer_id AND period = p_period;
    IF SQL%ROWCOUNT = 0 THEN INSERT INTO DWH_CORE.BONUS VALUES (p_period, r.customer_id, v_bonus); END IF;
  END IF;
END LOOP;

-- Databricks (required)
MERGE INTO dwh_migration.dwh_core.bonus t
USING (
  WITH cust AS (SELECT customer_id FROM dwh_migration.dwh_core.dim_customer WHERE is_current = 'Y'),
       fac AS (SELECT customer_id, SUM(amount) AS fact FROM dwh_migration.dwh_stg.stg_invoices
               WHERE period = p_period GROUP BY customer_id),
       rules AS (SELECT c.customer_id, CASE WHEN coalesce(f.fact, 0) > 100 THEN 10 ELSE 0 END AS bonus
                  FROM cust c LEFT JOIN fac f ON f.customer_id = c.customer_id)
  SELECT p_period AS period, customer_id, bonus FROM rules WHERE bonus > 0
) s
ON t.period = s.period AND t.customer_id = s.customer_id
WHEN MATCHED THEN UPDATE SET bonus = s.bonus
WHEN NOT MATCHED THEN INSERT (period, customer_id, bonus) VALUES (s.period, s.customer_id, s.bonus);
```

## 5. Style
- Header: `-- Migrated from Oracle (billing DWH) with Genie Migrate` + original object name.
- Keep the original business comments, translated into English.
