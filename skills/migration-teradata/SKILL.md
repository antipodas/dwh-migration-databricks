---
name: migration-teradata
description: "Rules to convert the Teradata marketing EDW (EDW_STG and EDW_MKT schemas; tables, views, macros and procedures) to Databricks SQL, targeting the dwh_migration catalog in Unity Catalog. Apply ONLY when the source code is Teradata SQL from this EDW, in a Migration Project or with Genie Code."
---

# Migration rules: Marketing EDW (Teradata) -> Databricks SQL

ALWAYS apply these rules when converting Teradata code from the marketing EDW.
For Oracle PL/SQL code use the `migration-oracle` skill, not this one.

## 1. Names and Unity Catalog
- Always use three-part names in the `dwh_migration` catalog:
  - `EDW_STG.<table>` -> `dwh_migration.edw_stg.<table>`
  - `EDW_MKT.<object>` -> `dwh_migration.edw_mkt.<object>`
- All identifiers (tables, columns, views, procedures) in lowercase snake_case, no quotes.

## 2. Data types
- `INTEGER` -> `INT`; `SMALLINT` -> `SMALLINT`; `BYTEINT` -> `TINYINT`; `DECIMAL(p,s)` -> `DECIMAL(p,s)`.
- `CHAR(n)` and `VARCHAR(n)` (any `CHARACTER SET`) -> `STRING`.
- `DATE FORMAT '...'` -> `DATE`; `TIMESTAMP(n)` -> `TIMESTAMP`. `DEFAULT CURRENT_TIMESTAMP(0)` -> `DEFAULT current_timestamp()`
  (and in that case `TBLPROPERTIES ('delta.feature.allowColumnDefaults' = 'supported')`).

## 3. DDL, views, macros and procedures
- `SET`/`MULTISET`, `FALLBACK`, `JOURNAL`, `CHECKSUM`, `MERGEBLOCKRATIO`, `COMPRESS`, `CHARACTER SET ... CASESPECIFIC`, `FORMAT`: remove.
- `PRIMARY INDEX` / `PARTITION BY RANGE_N` -> `CLUSTER BY` (partition column first). `UNIQUE PRIMARY INDEX` / `SET TABLE` -> informational `CONSTRAINT pk_... PRIMARY KEY (...)`.
- Secondary `INDEX` and `COLLECT STATISTICS` -> remove (Predictive Optimization).
- `BYTEINT` -> `TINYINT`. `CHAR(n)` -> `STRING`.
- `REPLACE VIEW` -> `CREATE OR REPLACE VIEW`. `LOCKING ROW FOR ACCESS` -> remove. `SEL`/`INS`/`UPD`/`DEL` -> full word.
- `REPLACE MACRO` -> `CREATE OR REPLACE PROCEDURE ... LANGUAGE SQL` (parameters `:P` -> `p`). `EXEC` -> `CALL`.
- `CREATE VOLATILE TABLE ... ON COMMIT PRESERVE ROWS` -> subquery or CTE in the statement that uses it (not temporary tables).
- `UPDATE t FROM ...` + `INSERT ... WHERE NOT EXISTS` -> a single `MERGE`.
- `ZEROIFNULL(x)` -> `coalesce(x, 0)`; `NULLIFZERO(x)` -> `nullif(x, 0)`; `INDEX(s, t)` -> `instr(s, t)`;
  `CAST(x AS DATE FORMAT 'YYYYMMDD')` -> `to_date(x, 'yyyyMMdd')`; `(date_col (FORMAT 'YYYY')) (CHAR(4))` -> `date_format(date_col, 'yyyy')`.
- `QUANTILE(n, x)` (0..n-1 ascending) -> `ntile(n) OVER (ORDER BY x) - 1`.
- `ACTIVITY_COUNT` -> count the affected rows with a follow-up query.
- Lateral column aliases: allowed, but NOT with `GROUP BY ALL` (`LATERAL_COLUMN_ALIAS_IN_GROUP_BY`): use an explicit `GROUP BY`.
- The `edw_mkt` tables do NOT carry `catalogManaged` (their procedures do not use `BEGIN ATOMIC`).
- BTEQ (`.LOGON`, `.IF ERRORCODE`, `.EXPORT`, `.OS`) is not converted: propose an equivalent Lakeflow Job.


## 4. Style
- Header: `-- Migrated from Teradata (EDW Marketing) with Genie Migrate` + original object name.
- Keep the original business comments, translated into English.
