-- =====================================================================
-- PASO 5 · MOVER Y PROBAR: datos a Delta y paridad con evidencia   (≈10 min en vivo)
-- Ejecuta cada PASO con el cursor dentro y Cmd+Shift+Enter.
--   5.1  Que ha llegado del origen (extractos TPT + manifiesto)
--   5.2  Carga a Delta con COPY INTO (idempotente: si se relanza, no duplica)
--   5.3  Controles de carga: filas, suma de control y hash por tabla contra el manifiesto del origen
--   5.4  Paridad del codigo convertido: validation/03_reconciliacion_teradata.sql (10 controles)
--   5.5  Decision de la oleada: GO / AJUSTAR / STOP
-- En produccion: Lakeflow Connect (CDC gestionado) o Federation para convivir con el origen (slides 19-20).
-- =====================================================================

-- PASO 5.1 · Lo que ha dejado el origen en la zona de aterrizaje
LIST '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/';

SELECT * FROM migracion_dwh.aterrizaje.manifiesto_extraccion ORDER BY tabla;

-- PASO 5.2 · Carga a Delta (Unity Catalog). Las tablas destino ya tienen el DDL convertido (tipos exactos).
CREATE SCHEMA IF NOT EXISTS migracion_dwh.edw_carga COMMENT 'EDW_STG cargado desde los extractos del origen';
CREATE TABLE IF NOT EXISTS migracion_dwh.edw_carga.cliente_hist     LIKE migracion_dwh.edw_stg.cliente_hist;
CREATE TABLE IF NOT EXISTS migracion_dwh.edw_carga.uso_diario       LIKE migracion_dwh.edw_stg.uso_diario;
CREATE TABLE IF NOT EXISTS migracion_dwh.edw_carga.campana          LIKE migracion_dwh.edw_stg.campana;
CREATE TABLE IF NOT EXISTS migracion_dwh.edw_carga.contacto_campana LIKE migracion_dwh.edw_stg.contacto_campana;
CREATE TABLE IF NOT EXISTS migracion_dwh.edw_carga.factura          LIKE migracion_dwh.edw_stg.factura;

COPY INTO migracion_dwh.edw_carga.cliente_hist
FROM (SELECT id_cliente::INT, nif, nombre, cod_segmento, provincia, fecha_alta::DATE, fecha_carga::DATE, usuario_carga
      FROM '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/cliente_hist')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

COPY INTO migracion_dwh.edw_carga.uso_diario
FROM (SELECT id_cliente::INT, fecha_uso::DATE, mb_datos::DECIMAL(15,3), min_voz::DECIMAL(12,2),
             num_sms::INT, importe_extra::DECIMAL(12,4)
      FROM '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/uso_diario')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

COPY INTO migracion_dwh.edw_carga.campana
FROM (SELECT id_campana::INT, nombre_campana, canal, fecha_inicio::DATE, fecha_fin::DATE, coste_total::DECIMAL(12,2)
      FROM '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/campana')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

COPY INTO migracion_dwh.edw_carga.contacto_campana
FROM (SELECT id_campana::INT, id_cliente::INT, fecha_contacto::DATE, canal, respuesta, importe_venta::DECIMAL(10,2)
      FROM '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/contacto_campana')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

COPY INTO migracion_dwh.edw_carga.factura
FROM (SELECT id_factura::BIGINT, id_cliente::INT, periodo, fecha_emision::DATE, importe_total::DECIMAL(12,2), estado_pago
      FROM '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/factura')
FILEFORMAT = CSV FORMAT_OPTIONS ('header' = 'true', 'delimiter' = '|');

-- PASO 5.3 · Controles de carga: lo que llega a Delta contra lo que dice el origen
CREATE OR REPLACE TABLE migracion_dwh.aterrizaje.controles_carga AS
WITH destino AS (
  SELECT 'cliente_hist' AS tabla, COUNT(*) AS filas, CAST(SUM(id_cliente) AS DECIMAL(38,4)) AS suma_control,
         SUM(CAST(xxhash64(id_cliente, nif, nombre, cod_segmento, provincia, fecha_alta, fecha_carga, usuario_carga) AS DECIMAL(38,0))) AS hash_control
  FROM migracion_dwh.edw_carga.cliente_hist
  UNION ALL
  SELECT 'uso_diario', COUNT(*), CAST(SUM(mb_datos) AS DECIMAL(38,4)),
         SUM(CAST(xxhash64(id_cliente, fecha_uso, mb_datos, min_voz, num_sms, importe_extra) AS DECIMAL(38,0)))
  FROM migracion_dwh.edw_carga.uso_diario
  UNION ALL
  SELECT 'campana', COUNT(*), CAST(SUM(coste_total) AS DECIMAL(38,4)),
         SUM(CAST(xxhash64(id_campana, nombre_campana, canal, fecha_inicio, fecha_fin, coste_total) AS DECIMAL(38,0)))
  FROM migracion_dwh.edw_carga.campana
  UNION ALL
  SELECT 'contacto_campana', COUNT(*), CAST(SUM(importe_venta) AS DECIMAL(38,4)),
         SUM(CAST(xxhash64(id_campana, id_cliente, fecha_contacto, canal, respuesta, importe_venta) AS DECIMAL(38,0)))
  FROM migracion_dwh.edw_carga.contacto_campana
  UNION ALL
  SELECT 'factura', COUNT(*), CAST(SUM(importe_total) AS DECIMAL(38,4)),
         SUM(CAST(xxhash64(id_factura, id_cliente, periodo, fecha_emision, importe_total, estado_pago) AS DECIMAL(38,0)))
  FROM migracion_dwh.edw_carga.factura
)
SELECT m.tabla,
       m.filas        AS filas_origen,  d.filas        AS filas_delta,
       m.suma_control AS suma_origen,   d.suma_control AS suma_delta,
       CASE WHEN m.filas = d.filas AND m.suma_control <=> d.suma_control AND m.hash_control = d.hash_control
            THEN 'OK' ELSE 'KO' END AS resultado
FROM migracion_dwh.aterrizaje.manifiesto_extraccion m
LEFT JOIN destino d ON d.tabla = m.tabla;

SELECT * FROM migracion_dwh.aterrizaje.controles_carga ORDER BY tabla;

-- PASO 5.4 · Paridad del codigo convertido: abre y ejecuta validation/03_reconciliacion_teradata.sql
--           (10 controles: 9 OK y 1 OK (tolerancia), acordada con negocio ANTES de convertir)

-- PASO 5.5 · Decision de la oleada, con evidencia
--   GO      = todos los controles de carga OK y 10/10 de paridad
--   AJUSTAR = algun KO con causa conocida (regla de skill, tolerancia, dato de origen)
--   STOP    = KO sin explicar: no se apaga el origen
SELECT COUNT(*)                                   AS controles_carga,
       COUNT_IF(resultado = 'OK')                 AS ok,
       COUNT_IF(resultado <> 'OK')                AS ko,
       CASE WHEN COUNT_IF(resultado <> 'OK') = 0 THEN 'GO (si la paridad del paso 5.4 es 10/10)'
            ELSE 'AJUSTAR / STOP: revisar las tablas en KO' END AS decision
FROM migracion_dwh.aterrizaje.controles_carga;

-- RESET (despues de la demo): vacia el destino para repetir la carga desde cero
-- DROP SCHEMA IF EXISTS migracion_dwh.edw_carga CASCADE;
