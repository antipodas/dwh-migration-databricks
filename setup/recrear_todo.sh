#!/bin/bash
# MONTA LA DEMO DESDE CERO (~20 min). Idempotente: si ya existe, lo rehace.
# Sube el kit, crea los datos sinteticos, despliega el codigo convertido, ejecuta las cadenas, prepara Medir y Mover
# y termina comprobando las reconciliaciones.
# NO crea los Migration Projects (solo se pueden crear desde la UI): ver GUION_DEMO.md, PARTE 2.
# Uso: PROFILE=<perfil> WAREHOUSE=<id del warehouse> setup/recrear_todo.sh
#      ... setup/recrear_todo.sh --solo-datos   (no vuelve a subir el kit: no toca la carpeta ni los Migration Projects)
set -e
cd "$(dirname "$0")/.."
P="${PROFILE:?Define PROFILE=<perfil de la CLI>}"; : "${WAREHOUSE:?Define WAREHOUSE=<id del SQL warehouse>}"
ME=$(databricks current-user me --profile "$P" -o json | python3 -c "import sys,json;print(json.load(sys.stdin)['userName'])")
W="/Users/$ME/migracion-partners"
SOLO_DATOS=0; [ "$1" = "--solo-datos" ] && SOLO_DATOS=1
LOG="/tmp/recrear_demo_$(date +%H%M%S).log"
echo "Log completo en $LOG"
paso() { echo; echo "=== [$(date +%H:%M:%S)] $1"; }

# Coste: la demo no crea el warehouse, solo lo arranca. Avisa si no se apaga solo (auto stop 0 = nunca, o mas de 10 min).
avisar_autostop() {
  local a
  a=$(databricks warehouses get "$WAREHOUSE" --profile "$P" -o json 2>/dev/null | python3 -c "import sys,json;print(json.load(sys.stdin).get('auto_stop_mins','?'))" 2>/dev/null) || true
  if [ -z "$a" ] || [ "$a" = "?" ]; then echo "AVISO COSTE: no puedo leer el auto stop del warehouse $WAREHOUSE. Compruebalo en la UI."
  elif [ "$a" = 0 ] || [ "$a" -gt 10 ]; then echo "AVISO COSTE: el warehouse $WAREHOUSE para tras $a min sin uso (0 = nunca). Ajusta Auto stop a 10 min en la configuracion del warehouse (UI)."
  fi
}
paso "1/8 Arrancando el warehouse $WAREHOUSE"
databricks warehouses start "$WAREHOUSE" --profile "$P" >/dev/null 2>&1 || true
avisar_autostop

if [ $SOLO_DATOS = 1 ]; then
  paso "2/8 (--solo-datos) No se sube el kit: se conservan la carpeta $W y los Migration Projects"
  databricks workspace get-status "$W" --profile "$P" >/dev/null 2>&1 || { echo "ERROR: no existe $W. Ejecuta sin --solo-datos."; exit 1; }
else
paso "2/8 Subiendo el kit a $W"
databricks workspace import-dir . "$W" --profile "$P" --overwrite >>"$LOG" 2>&1
fi
for d in proyectos converted/ensayo_td converted/backup_td converted/backup_ora converted/vivo_td converted/cursor converted/cursor_sin_skill; do
  databricks workspace mkdirs "$W/$d" --profile "$P"
done

paso "3/8 Oracle: datos, codigo convertido y cadena diaria (~10 min, sin mostrar nada: es normal)"
setup/run.sh setup/01_setup_datos_staging.sql converted_backup/0[1-9]_*.sql setup/02_activar_catalog_commits.sql \
             validation/00_ejecutar_cadena.sql >>"$LOG" 2>&1

paso "4/8 Teradata: datos, codigo de referencia y cadena mensual"
setup/run.sh setup/03_setup_staging_teradata.sql converted_reference_teradata/0*.sql \
             validation/02_ejecutar_cadena_teradata.sql >>"$LOG" 2>&1

paso "5/8 Cursor de Oracle: tablas de bonos y versiones A (literal) y B (conjuntos)"
setup/run.sh rewrite_oracle_cursor/00_tabla_bonos.sql rewrite_oracle_cursor/01_traduccion_literal.sql \
             rewrite_oracle_cursor/02_reescritura_set_based.sql setup/04_bonos_catalog_commits.sql >>"$LOG" 2>&1

paso "6/8 Paso 1 · Medir: log de consultas sintetico y codigo en el volumen"
setup/run.sh medir/00_setup_medir.sql >>"$LOG" 2>&1
PROFILE="$P" medir/subir_codigo.sh >>"$LOG" 2>&1

paso "7/8 Paso 5 · Mover: extractos del origen y manifiesto"
setup/run.sh mover/00_setup_extractos.sql >>"$LOG" 2>&1

paso "8/8 Comprobando: reconciliacion Oracle y Teradata"
OUT=$(setup/run.sh validation/01_reconciliacion.sql validation/03_reconciliacion_teradata.sql 2>&1); echo "$OUT" >>"$LOG"
OK=$(echo "$OUT" | grep -cE '\| OK( \(tolerancia\))?$' || true)
KO=$(echo "$OUT" | grep -cE '\| KO$' || true)
echo "$OUT" | grep -E '\| (OK|KO|OK \(tolerancia\))$'
echo
if [ "$KO" = "0" ] && [ "$OK" -ge 20 ]; then
  echo "LISTO: $OK controles OK y 0 KO."
else
  echo "ATENCION: $OK OK y $KO KO. Mira el log: $LOG"; exit 1
fi
echo "Falta (solo desde la UI): crear los Migration Projects, ver GUION_DEMO.md, PARTE 2 (pasos 2.1 a 2.6)."
