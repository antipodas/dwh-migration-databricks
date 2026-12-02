#!/bin/bash
# DEJA LA DEMO LISTA PARA EMPEZAR (ejecutar a T-30 min y despues de cada ensayo). ~1 min.
#   - arranca el warehouse
#   - quita las skills (en directo se pone la de Teradata)
#   - vacia lo que crea el paso 5 · Mover (para que el COPY INTO cargue en directo)
#   - comprueba que estan los datos, el codigo desplegado y los extractos
# Uso: PROFILE=<perfil> WAREHOUSE=<id del warehouse> setup/preparar_demo.sh
cd "$(dirname "$0")/.."
P="${PROFILE:?Define PROFILE=<perfil de la CLI>}"; : "${WAREHOUSE:?Define WAREHOUSE=<id del SQL warehouse>}"
echo "1/4 Arrancando el warehouse..."
databricks warehouses start "$WAREHOUSE" --profile "$P" >/dev/null 2>&1 || true
echo "2/4 Quitando skills..."
PROFILE="$P" setup/skill_off.sh >/dev/null 2>&1
echo "3/4 Reseteando el paso 5 (Mover)..."
T=$(mktemp /tmp/prep_XXXX); mv "$T" "$T.sql"; T="$T.sql"
cat > "$T" <<'SQL'
DROP SCHEMA IF EXISTS migracion_dwh.edw_carga CASCADE;
DROP TABLE IF EXISTS migracion_dwh.aterrizaje.controles_carga;
SQL
setup/run.sh "$T" >/dev/null 2>&1 || { echo "ERROR al resetear: existe el catalogo migracion_dwh? (si no: setup/recrear_todo.sh --solo-datos)"; exit 1; }
echo "4/4 Comprobando..."
cat > "$T" <<'SQL'
SELECT 'clientes staging Oracle (5000)' AS que, CAST(COUNT(*) AS STRING) AS valor FROM migracion_dwh.dwh_stg.stg_clientes
UNION ALL SELECT 'procedimiento cursor literal (A)', CAST(COUNT(*) AS STRING) FROM migracion_dwh.information_schema.routines WHERE routine_name = 'pkg_bonos_p_recalcula_bonos_literal'
UNION ALL SELECT 'procedimiento cursor conjuntos (B)', CAST(COUNT(*) AS STRING) FROM migracion_dwh.information_schema.routines WHERE routine_name = 'pkg_bonos_p_recalcula_bonos'
UNION ALL SELECT 'filas uso_mensual Teradata', CAST(COUNT(*) AS STRING) FROM migracion_dwh.edw_mkt.uso_mensual
UNION ALL SELECT 'consultas en el log del origen (Medir)', CAST(COUNT(*) AS STRING) FROM migracion_dwh.origen_meta.log_consultas_origen
UNION ALL SELECT 'tablas en el manifiesto (Mover, 5)', CAST(COUNT(*) AS STRING) FROM migracion_dwh.aterrizaje.manifiesto_extraccion
SQL
OUT=$(setup/run.sh "$T" 2>&1); rm -f "$T"
echo "$OUT" | grep -E '^\s+.* \| ' | grep -v 'que | valor'
if echo "$OUT" | grep -q FAILED; then echo "ATENCION: falta algo. Ejecuta setup/recrear_todo.sh --solo-datos"; exit 1; fi
echo
echo "LISTO PARA EMPEZAR. Ahora abre las 10 pestanas (GUION_DEMO.md, PARTE 3, paso 3.2)."
