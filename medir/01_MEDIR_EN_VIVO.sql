-- =====================================================================
-- PASO 1 · MEDIR: ¿que hay en el origen y que va en la primera oleada?   (≈5 min en vivo)
-- Ejecuta cada PASO con el cursor dentro y Cmd+Shift+Enter.
-- Dos fuentes de verdad: el CODIGO (que hay y lo dificil que es) y el USO (que se consulta y cuanto).
-- Cruzadas, salen las oleadas: uso alto + complejidad baja = primera oleada.
-- En un proyecto real esto se completa con el Analyze de Genie Migrate (paso 2) y con el perfil del origen.
-- =====================================================================

-- PASO 1.1 · Inventario del codigo legacy: lineas, sentencias y construcciones que encarecen la migracion
CREATE OR REPLACE TABLE migracion_dwh.origen_meta.inventario_codigo AS
WITH f AS (
  SELECT element_at(split(_metadata.file_path, '/'), -2) AS carpeta,
         element_at(split(_metadata.file_path, '/'), -1) AS fichero,
         upper(value) AS codigo
  FROM read_files('/Volumes/migracion_dwh/origen_meta/codigo_origen/*/*', format => 'text', wholeText => true)
),
c AS (
  SELECT carpeta, fichero,
         CASE WHEN fichero LIKE '%.btq'          THEN 'TERADATA BTEQ'
              WHEN carpeta LIKE 'teradata%'      THEN 'TERADATA'
              WHEN carpeta LIKE 'oracle%'        THEN 'ORACLE PL/SQL'
              WHEN carpeta LIKE 'tsql%'          THEN 'T-SQL' END                          AS dialecto,
         size(split(codigo, '\n'))                                                         AS lineas,
         regexp_count(codigo, ';')                                                         AS sentencias,
         regexp_count(codigo, r'\bCURSOR\b|\bLOOP\b|\bWHILE\b|\bFETCH\b')                  AS bucles_cursores,
         regexp_count(codigo, r'PACKAGE\s+BODY|\bMACRO\b|\bPROCEDURE\b')                    AS procedimientos,
         regexp_count(codigo, r'EXECUTE\s+IMMEDIATE|DBMS_SQL|\bEXEC\s*\(')                  AS sql_dinamico,
         regexp_count(codigo, r'DBMS_SCHEDULER|UTL_MAIL|UTL_FILE|DBMS_JOB')                 AS dependencias_sistema,
         regexp_count(codigo, r'\bQUALIFY\b|CONNECT\s+BY|\bQUANTILE\b|\bVOLATILE\b|\bMERGE\b|UPDATE\s+\w+\s+FROM') AS sintaxis_propietaria,
         regexp_count(codigo, r'(?m)^\s*\.(LOGON|IF|GOTO|EXPORT|IMPORT|QUIT|RUN)\b')        AS comandos_bteq,
         array_distinct(regexp_extract_all(codigo,
           r'(?:CREATE|REPLACE)\s+(?:OR\s+(?:REPLACE|ALTER)\s+)?(?:(?:MULTISET|SET|BITMAP)\s+)?(?:TABLE|VIEW|MACRO|PROCEDURE|PACKAGE\s+BODY|PACKAGE|FUNCTION)\s+([A-Z_]+\.[A-Z_]+)', 1)) AS objetos_creados
  FROM f
)
SELECT *,
       -- puntuacion orientativa: cada criterio se ajusta con el cliente (es la base del presupuesto)
       round(lineas / 40 + 4 * bucles_cursores + 3 * sql_dinamico + 3 * dependencias_sistema
             + 1 * sintaxis_propietaria + 1 * procedimientos, 1)                           AS puntuacion,
       CASE WHEN comandos_bteq > 0                                                    THEN '4 · REDISENAR (orquestacion)'
            WHEN bucles_cursores > 0 OR sql_dinamico > 0 OR dependencias_sistema > 0  THEN '3 · ALTA (reescritura)'
            WHEN procedimientos > 0 OR sintaxis_propietaria >= 3 OR lineas > 120       THEN '2 · MEDIA'
            ELSE '1 · BAJA' END                                                         AS complejidad
FROM c;

SELECT dialecto, fichero, lineas, sentencias, bucles_cursores, sql_dinamico, dependencias_sistema,
       sintaxis_propietaria, comandos_bteq, puntuacion, complejidad
FROM migracion_dwh.origen_meta.inventario_codigo
ORDER BY dialecto, complejidad, fichero;

-- PASO 1.2 · Resumen por dialecto: no todos los origenes cuestan lo mismo
SELECT dialecto,
       COUNT(*)                                             AS ficheros,
       SUM(lineas)                                          AS lineas,
       SUM(bucles_cursores)                                 AS bucles_cursores,
       COUNT_IF(complejidad LIKE '3%' OR complejidad LIKE '4%') AS ficheros_alta_o_redisenar,
       round(SUM(puntuacion), 1)                            AS puntuacion_total
FROM migracion_dwh.origen_meta.inventario_codigo
GROUP BY dialecto ORDER BY puntuacion_total DESC;

-- PASO 1.3 · Uso real del origen (90 dias de log de consultas): que se usa, quien y cuanto cuesta
SELECT plataforma, objeto, consumidor,
       COUNT(*)                          AS consultas_90d,
       COUNT(DISTINCT usuario)           AS usuarios,
       round(SUM(cpu_seg) / 3600, 1)     AS horas_cpu_90d
FROM migracion_dwh.origen_meta.log_consultas_origen
GROUP BY ALL
ORDER BY consultas_90d DESC;

-- PASO 1.4 · Codigo x uso = propuesta de oleadas, por dominio
--   sin ficheros de complejidad alta + uso de BI alto -> OLEADA 1 (valor visible pronto, poco riesgo)
--   con logica procedural (cursores, SQL dinamico)    -> OLEADA 2+: piloto de reescritura del patron mas dificil
--   orquestacion (BTEQ, DBMS_SCHEDULER)               -> se redisena como Lakeflow Jobs, no se convierte
WITH obj AS (
  SELECT CASE WHEN i.carpeta LIKE 'teradata%' THEN 'Teradata · EDW marketing'
              WHEN i.carpeta LIKE 'oracle%'   THEN 'Oracle · DWH facturacion' END AS dominio,
         i.*, o AS objeto
  FROM migracion_dwh.origen_meta.inventario_codigo i LATERAL VIEW OUTER explode(objetos_creados) e AS o
  WHERE i.dialecto <> 'T-SQL'                    -- el T-SQL es solo de respaldo para preguntas
),
fich AS (
  SELECT dominio,
         COUNT(DISTINCT fichero)                                           AS ficheros,
         COUNT(DISTINCT objeto)                                            AS objetos,
         COUNT(DISTINCT CASE WHEN complejidad LIKE '3%' THEN fichero END)  AS ficheros_alta,
         COUNT(DISTINCT CASE WHEN complejidad LIKE '4%' OR dependencias_sistema > 0 THEN fichero END) AS ficheros_orquestacion
  FROM obj GROUP BY dominio
),
uso AS (
  SELECT obj.dominio, COUNT(*) AS consultas_90d, COUNT(DISTINCT l.usuario) AS usuarios
  FROM migracion_dwh.origen_meta.log_consultas_origen l
  JOIN (SELECT DISTINCT dominio, objeto FROM obj) obj ON obj.objeto = l.objeto
  GROUP BY obj.dominio
)
SELECT f.dominio, f.ficheros, f.objetos, f.ficheros_alta, f.ficheros_orquestacion,
       u.consultas_90d, u.usuarios,
       CASE WHEN f.ficheros_alta = 0 THEN 'OLEADA 1 · convertir con skill y probar paridad'
            ELSE 'OLEADA 2+ · piloto de reescritura (cursor) y luego el resto' END AS propuesta,
       CASE WHEN f.ficheros_orquestacion > 0 THEN 'Redisenar como Lakeflow Jobs' ELSE '-' END AS orquestacion
FROM fich f JOIN uso u ON u.dominio = f.dominio
ORDER BY propuesta;

-- PASO 1.5 · Lo que no se migra: objetos sin una sola consulta en 90 dias (candidatos a retirar)
SELECT i.dialecto, o AS objeto, i.fichero
FROM migracion_dwh.origen_meta.inventario_codigo i LATERAL VIEW explode(objetos_creados) e AS o
WHERE i.dialecto <> 'T-SQL'
  AND o NOT IN (SELECT DISTINCT objeto FROM migracion_dwh.origen_meta.log_consultas_origen)
ORDER BY 1, 2;
