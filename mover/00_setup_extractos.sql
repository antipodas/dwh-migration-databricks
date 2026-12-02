-- =====================================================================
-- Setup del PASO 5 · MOVER (empresa ficticia, datos sinteticos)
-- Simula la "entrega" de datos del origen: los extractos que dejaria Teradata (TPT export) en una zona
-- de aterrizaje, con su manifiesto de control (filas, suma de control y hash por tabla).
-- Los extractos se generan a partir de migracion_dwh.edw_stg (ejecutar antes setup/03). Re-ejecutable.
-- En un proyecto real: Lakeflow Connect (CDC desde la base de datos), Lakehouse Federation para la
-- convivencia, o extractos masivos (TPT / Data Pump / unload) + COPY INTO / Auto Loader.
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS migracion_dwh.aterrizaje COMMENT 'Zona de aterrizaje de los extractos del origen (paso 5 · Mover)';
CREATE VOLUME IF NOT EXISTS migracion_dwh.aterrizaje.extractos_teradata COMMENT 'Extractos TPT de EDW_STG (CSV con | y cabecera)';

INSERT OVERWRITE DIRECTORY '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/cliente_hist'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM migracion_dwh.edw_stg.cliente_hist;

INSERT OVERWRITE DIRECTORY '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/uso_diario'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM migracion_dwh.edw_stg.uso_diario;

INSERT OVERWRITE DIRECTORY '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/campana'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM migracion_dwh.edw_stg.campana;

INSERT OVERWRITE DIRECTORY '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/contacto_campana'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM migracion_dwh.edw_stg.contacto_campana;

INSERT OVERWRITE DIRECTORY '/Volumes/migracion_dwh/aterrizaje/extractos_teradata/factura'
USING CSV OPTIONS (header 'true', delimiter '|')
SELECT * FROM migracion_dwh.edw_stg.factura;

-- Manifiesto de control "del origen": lo calcula el proceso de extraccion antes de enviar los ficheros
CREATE OR REPLACE TABLE migracion_dwh.aterrizaje.manifiesto_extraccion
COMMENT 'Totales de control por tabla calculados en el origen al extraer (como el fichero de control de TPT)'
AS
SELECT 'cliente_hist' AS tabla, COUNT(*) AS filas, CAST(SUM(id_cliente) AS DECIMAL(38,4)) AS suma_control,
       SUM(CAST(xxhash64(id_cliente, nif, nombre, cod_segmento, provincia, fecha_alta, fecha_carga, usuario_carga) AS DECIMAL(38,0))) AS hash_control
FROM migracion_dwh.edw_stg.cliente_hist
UNION ALL
SELECT 'uso_diario', COUNT(*), CAST(SUM(mb_datos) AS DECIMAL(38,4)),
       SUM(CAST(xxhash64(id_cliente, fecha_uso, mb_datos, min_voz, num_sms, importe_extra) AS DECIMAL(38,0)))
FROM migracion_dwh.edw_stg.uso_diario
UNION ALL
SELECT 'campana', COUNT(*), CAST(SUM(coste_total) AS DECIMAL(38,4)),
       SUM(CAST(xxhash64(id_campana, nombre_campana, canal, fecha_inicio, fecha_fin, coste_total) AS DECIMAL(38,0)))
FROM migracion_dwh.edw_stg.campana
UNION ALL
SELECT 'contacto_campana', COUNT(*), CAST(SUM(importe_venta) AS DECIMAL(38,4)),
       SUM(CAST(xxhash64(id_campana, id_cliente, fecha_contacto, canal, respuesta, importe_venta) AS DECIMAL(38,0)))
FROM migracion_dwh.edw_stg.contacto_campana
UNION ALL
SELECT 'factura', COUNT(*), CAST(SUM(importe_total) AS DECIMAL(38,4)),
       SUM(CAST(xxhash64(id_factura, id_cliente, periodo, fecha_emision, importe_total, estado_pago) AS DECIMAL(38,0)))
FROM migracion_dwh.edw_stg.factura;

SELECT * FROM migracion_dwh.aterrizaje.manifiesto_extraccion ORDER BY tabla;
