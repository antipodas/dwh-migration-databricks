-- =====================================================================
-- STEP 1 · MEASURE: what is in the source and what goes in the first wave?   (about 5 min live)
-- Run each STEP with the cursor inside it and Cmd+Shift+Enter.
-- Two sources of truth: the CODE (what is there and how hard it is) and the USAGE (what is queried and how much).
-- Crossed together, they give the waves: high usage + low complexity = first wave.
-- In a real project this is completed with the Analyze step of Genie Migrate (step 2) and with the source profile.
-- =====================================================================

-- STEP 1.1 · Inventory of the legacy code: code lines, statements and constructs that make the migration more expensive
CREATE OR REPLACE TABLE dwh_migration.source_meta.code_inventory AS
WITH f AS (
  SELECT element_at(split(_metadata.file_path, '/'), -2) AS folder,
         element_at(split(_metadata.file_path, '/'), -1) AS file,
         upper(value) AS code
  FROM read_files('/Volumes/dwh_migration/source_meta/source_code/*/*', format => 'text', wholeText => true)
),
c AS (
  SELECT folder, file,
         CASE WHEN file LIKE '%.btq'          THEN 'TERADATA BTEQ'
              WHEN folder LIKE 'teradata%'      THEN 'TERADATA'
              WHEN folder LIKE 'oracle%'        THEN 'ORACLE PL/SQL'
              WHEN folder LIKE 'tsql%'          THEN 'T-SQL' END                          AS dialect,
         size(split(code, '\n'))                                                         AS code_lines,
         regexp_count(code, ';')                                                         AS statements,
         regexp_count(code, r'\bCURSOR\b|\bLOOP\b|\bWHILE\b|\bFETCH\b')                  AS loop_cursors,
         regexp_count(code, r'PACKAGE\s+BODY|\bMACRO\b|\bPROCEDURE\b')                    AS procedures,
         regexp_count(code, r'EXECUTE\s+IMMEDIATE|DBMS_SQL|\bEXEC\s*\(')                  AS dynamic_sql,
         regexp_count(code, r'DBMS_SCHEDULER|UTL_MAIL|UTL_FILE|DBMS_JOB')                 AS system_deps,
         regexp_count(code, r'\bQUALIFY\b|CONNECT\s+BY|\bQUANTILE\b|\bVOLATILE\b|\bMERGE\b|UPDATE\s+\w+\s+FROM') AS proprietary_syntax,
         regexp_count(code, r'(?m)^\s*\.(LOGON|IF|GOTO|EXPORT|IMPORT|QUIT|RUN)\b')        AS bteq_commands,
         array_distinct(regexp_extract_all(code,
           r'(?:CREATE|REPLACE)\s+(?:OR\s+(?:REPLACE|ALTER)\s+)?(?:(?:MULTISET|SET|BITMAP)\s+)?(?:TABLE|VIEW|MACRO|PROCEDURE|PACKAGE\s+BODY|PACKAGE|FUNCTION)\s+([A-Z_]+\.[A-Z_]+)', 1)) AS created_objects
  FROM f
)
SELECT *,
       -- indicative score: each criterion is adjusted with the client (it is the basis of the budget)
       round(code_lines / 40 + 4 * loop_cursors + 3 * dynamic_sql + 3 * system_deps
             + 1 * proprietary_syntax + 1 * procedures, 1)                           AS score,
       CASE WHEN bteq_commands > 0                                                    THEN '4 · REDESIGN (orchestration)'
            WHEN loop_cursors > 0 OR dynamic_sql > 0 OR system_deps > 0  THEN '3 · HIGH (rewrite)'
            WHEN procedures > 0 OR proprietary_syntax >= 3 OR code_lines > 120       THEN '2 · MEDIUM'
            ELSE '1 · LOW' END                                                         AS complexity
FROM c;

SELECT dialect, file, code_lines, statements, loop_cursors, dynamic_sql, system_deps,
       proprietary_syntax, bteq_commands, score, complexity
FROM dwh_migration.source_meta.code_inventory
ORDER BY dialect, complexity, file;

-- STEP 1.2 · Summary by dialect: not all sources cost the same
SELECT dialect,
       COUNT(*)                                             AS files,
       SUM(code_lines)                                      AS code_lines,
       SUM(loop_cursors)                                    AS loop_cursors,
       COUNT_IF(complexity LIKE '3%' OR complexity LIKE '4%') AS files_high_or_redesign,
       round(SUM(score), 1)                                 AS total_score
FROM dwh_migration.source_meta.code_inventory
GROUP BY dialect ORDER BY total_score DESC;

-- STEP 1.3 · Real usage of the source (90 days of query log): what is used, by whom and how much it costs
SELECT platform, object_name, consumer,
       COUNT(*)                          AS queries_90d,
       COUNT(DISTINCT user_name)         AS users,
       round(SUM(cpu_sec) / 3600, 1)     AS cpu_hours_90d
FROM dwh_migration.source_meta.source_query_log
GROUP BY ALL
ORDER BY queries_90d DESC;

-- STEP 1.4 · Code x usage = wave proposal, by domain
--   no high-complexity files + high BI usage -> WAVE 1 (visible value soon, low risk)
--   with procedural logic (cursors, dynamic SQL)    -> WAVE 2+: pilot a rewrite of the hardest pattern
--   orchestration (BTEQ, DBMS_SCHEDULER)               -> redesigned as Lakeflow Jobs, not converted
WITH obj AS (
  SELECT CASE WHEN i.folder LIKE 'teradata%' THEN 'Teradata · EDW marketing'
              WHEN i.folder LIKE 'oracle%'   THEN 'Oracle · DWH billing' END AS domain,
         i.*, o AS object_name
  FROM dwh_migration.source_meta.code_inventory i LATERAL VIEW OUTER explode(created_objects) e AS o
  WHERE i.dialect <> 'T-SQL'                    -- T-SQL is only a backup for questions
),
files AS (
  SELECT domain,
         COUNT(DISTINCT file)                                              AS files,
         COUNT(DISTINCT object_name)                                       AS objects,
         COUNT(DISTINCT CASE WHEN complexity LIKE '3%' THEN file END)      AS files_high,
         COUNT(DISTINCT CASE WHEN complexity LIKE '4%' OR system_deps > 0 THEN file END) AS files_orchestration
  FROM obj GROUP BY domain
),
usage AS (
  SELECT obj.domain, COUNT(*) AS queries_90d, COUNT(DISTINCT l.user_name) AS users
  FROM dwh_migration.source_meta.source_query_log l
  JOIN (SELECT DISTINCT domain, object_name FROM obj) obj ON obj.object_name = l.object_name
  GROUP BY obj.domain
)
SELECT f.domain, f.files, f.objects, f.files_high, f.files_orchestration,
       u.queries_90d, u.users,
       CASE WHEN f.files_high = 0 THEN 'WAVE 1 · convert with skill and test parity'
            ELSE 'WAVE 2+ · pilot a rewrite (cursor), then the rest' END AS proposal,
       CASE WHEN f.files_orchestration > 0 THEN 'Redesign as Lakeflow Jobs' ELSE '-' END AS orchestration
FROM files f JOIN usage u ON u.domain = f.domain
ORDER BY proposal;

-- STEP 1.5 · What is not migrated: objects without a single query in 90 days (candidates to retire)
SELECT i.dialect, o AS object_name, i.file
FROM dwh_migration.source_meta.code_inventory i LATERAL VIEW explode(created_objects) e AS o
WHERE i.dialect <> 'T-SQL'
  AND o NOT IN (SELECT DISTINCT object_name FROM dwh_migration.source_meta.source_query_log)
ORDER BY 1, 2;
