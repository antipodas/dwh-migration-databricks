-- =====================================================================
-- Setup del PASO 1 · MEDIR (empresa ficticia, datos sinteticos)
-- Crea:
--   * migracion_dwh.origen_meta                 esquema con los metadatos del origen
--   * volumen origen_meta.codigo_origen         aqui se sube la carpeta source/ (ver medir/subir_codigo.sh)
--   * tabla  origen_meta.log_consultas_origen   log de consultas de 90 dias, al estilo de DBQL (Teradata)
--                                               y V$SQL/AWR (Oracle): quien consulta que objeto y cuanto cuesta
-- En un cliente real este log se extrae del origen (DBC.QryLogV en Teradata, AWR/V$SQL en Oracle,
-- query_history en Snowflake...). Aqui es sintetico y determinista. Re-ejecutable.
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS migracion_dwh.origen_meta COMMENT 'Metadatos del origen: codigo legacy y log de consultas (paso 1 · Medir)';
CREATE VOLUME IF NOT EXISTS migracion_dwh.origen_meta.codigo_origen COMMENT 'Copia del codigo legacy (carpeta source/ del kit)';

-- Perfil de uso por objeto: consultas al dia, usuarios distintos, coste medio y quien lo consume.
-- Historia: las vistas de marketing (Teradata) las usa mucho el BI; la facturacion (Oracle) es critica
-- y muy usada; el paquete de bonos (cursor) se ejecuta una vez al dia; hay una vista que nadie usa.
CREATE OR REPLACE TABLE migracion_dwh.origen_meta.perfil_uso_sintetico AS
SELECT * FROM VALUES
  -- plataforma, objeto,                              consultas_dia, usuarios, cpu_seg_medio, consumidor
  ('TERADATA', 'EDW_MKT.V_CLIENTE_VIGENTE',            380, 140, 0.8,   'BI (Power BI)'),
  ('TERADATA', 'EDW_MKT.V_KPI_CAMPANAS',               260,  95, 1.4,   'BI (Power BI)'),
  ('TERADATA', 'EDW_MKT.V_TOP_CAMPANAS_CANAL',           0,   0, 0.0,   '-'),
  ('TERADATA', 'EDW_MKT.USO_MENSUAL',                  120,  40, 2.1,   'BI + analistas'),
  ('TERADATA', 'EDW_MKT.SEGMENTO_VALOR',                90,  35, 1.2,   'Analistas de marketing'),
  ('TERADATA', 'EDW_MKT.RESPUESTA_CAMPANA',             70,  25, 1.0,   'Analistas de marketing'),
  ('TERADATA', 'EDW_MKT.M_CARGA_USO_MENSUAL',            1,   1, 95.0,  'Cadena BTEQ mensual'),
  ('TERADATA', 'EDW_MKT.SP_SEGMENTACION_VALOR',          1,   1, 140.0, 'Cadena BTEQ mensual'),
  ('TERADATA', 'EDW_MKT.LOG_CARGA',                      6,   2, 0.1,   'Operacion'),
  ('ORACLE',   'DWH_CORE.DIM_CLIENTE',                 310, 120, 0.9,   'Facturacion + BI'),
  ('ORACLE',   'DWH_CORE.FACT_TRAFICO_DIARIO',         240,  60, 6.5,   'Facturacion + BI'),
  ('ORACLE',   'DWH_CORE.FACT_FACTURACION_MENSUAL',    220,  80, 3.2,   'Finanzas'),
  ('ORACLE',   'DWH_CORE.PKG_FACTURACION',              30,   2, 410.0, 'Cadena diaria (DBMS_SCHEDULER)'),
  ('ORACLE',   'DWH_CORE.PKG_ORQUESTACION',              1,   1, 30.0,  'DBMS_SCHEDULER'),
  ('ORACLE',   'DWH_CORE.SP_CARGA_DIM_CLIENTE',          1,   1, 60.0,  'Cadena diaria (DBMS_SCHEDULER)'),
  ('ORACLE',   'DWH_CORE.SP_CARGA_FACT_TRAFICO',         1,   1, 380.0, 'Cadena diaria (DBMS_SCHEDULER)'),
  ('ORACLE',   'DWH_CORE.PKG_BONOS',                     1,   1, 900.0, 'Cadena diaria (DBMS_SCHEDULER)'),
  ('ORACLE',   'DWH_CORE.V_DIM_TARIFA',                150,  50, 0.4,   'BI'),
  ('ORACLE',   'DWH_CORE.PKG_LOG',                      40,   2, 0.0,   'Operacion'),
  ('ORACLE',   'DWH_CORE.LOG_PROCESOS',                  5,   2, 0.1,   'Operacion'),
  ('ORACLE',   'DWH_MART.MART_ARPU_SEGMENTO',          110,  45, 0.7,   'Direccion comercial'),
  ('ORACLE',   'DWH_MART.MART_RIESGO_CHURN',            85,  30, 0.9,   'Retencion'),
  ('ORACLE',   'DWH_MART.V_JERARQUIA_EMPRESAS',         60,  20, 2.8,   'Empresas'),
  ('ORACLE',   'DWH_MART.SP_MART_ARPU_SEGMENTO',         1,   1, 45.0,  'Cadena diaria (DBMS_SCHEDULER)'),
  ('ORACLE',   'DWH_MART.SP_MART_RIESGO_CHURN',          1,   1, 70.0,  'Cadena diaria (DBMS_SCHEDULER)')
AS t(plataforma, objeto, consultas_dia, usuarios, cpu_seg_medio, consumidor);

-- Log de consultas de 90 dias (1-ago a 29-oct-2026): una fila por consulta. ~240.000 filas.
CREATE OR REPLACE TABLE migracion_dwh.origen_meta.log_consultas_origen
COMMENT 'Log de consultas del origen (sintetico): equivalente a DBQL / V$SQL, 90 dias'
AS
WITH dias AS (SELECT explode(sequence(DATE'2026-08-01', DATE'2026-10-29')) AS fecha),
base AS (
  SELECT p.*, d.fecha,
         -- menos uso en fin de semana para el BI
         CASE WHEN dayofweek(d.fecha) IN (1, 7) AND p.consultas_dia > 10 THEN CAST(p.consultas_dia * 0.2 AS INT)
              ELSE p.consultas_dia END AS n
  FROM migracion_dwh.origen_meta.perfil_uso_sintetico p CROSS JOIN dias d
  WHERE p.consultas_dia > 0
)
SELECT plataforma,
       fecha,
       objeto,
       concat('usr_', lower(plataforma), '_', CAST(abs(xxhash64(objeto, fecha, i)) % greatest(usuarios, 1) AS STRING)) AS usuario,
       consumidor,
       CASE WHEN objeto RLIKE '\\.(V_|MART_|DIM_|FACT_|USO_|SEGMENTO_|RESPUESTA_)' THEN 'SELECT' ELSE 'EXEC' END AS tipo_sentencia,
       CAST(cpu_seg_medio * (0.5 + (abs(xxhash64(objeto, fecha, i, 'cpu')) % 100) / 100.0) AS DECIMAL(12,2)) AS cpu_seg
FROM base
LATERAL VIEW explode(sequence(1, n)) s AS i;

SELECT plataforma, COUNT(*) AS consultas, COUNT(DISTINCT objeto) AS objetos
FROM migracion_dwh.origen_meta.log_consultas_origen GROUP BY plataforma ORDER BY plataforma;
