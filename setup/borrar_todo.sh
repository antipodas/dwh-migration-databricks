#!/bin/bash
# BORRA TODO lo de la demo en el workspace:
#   - el catalogo migracion_dwh (datos, codigo desplegado, volumenes) con CASCADE
#   - la carpeta /Users/<tu usuario>/migracion-partners (kit, conversiones y MIGRATION PROJECTS)
#   - las skills migracion-teradata y migracion-oracle
# No toca nada mas del workspace (ni warehouses, ni otros catalogos, ni otras carpetas).
# Uso: PROFILE=<perfil> setup/borrar_todo.sh                (pide escribir BORRAR para confirmar)
#      PROFILE=<perfil> setup/borrar_todo.sh --solo-datos   (borra catalogo y skills; CONSERVA la carpeta y los Migration Projects)
#      ... --si                                             (sin preguntar; combinable con --solo-datos)
cd "$(dirname "$0")/.."
P="${PROFILE:?Define PROFILE=<perfil de la CLI>}"
ME=$(databricks current-user me --profile "$P" -o json | python3 -c "import sys,json;print(json.load(sys.stdin)['userName'])") || exit 1
HOST=$(databricks auth describe --profile "$P" 2>/dev/null | grep -m1 -i host | awk '{print $NF}')
W="/Users/$ME/migracion-partners"
SI=0; SOLO_DATOS=0
for a in "$@"; do case "$a" in --si) SI=1 ;; --solo-datos) SOLO_DATOS=1 ;; *) echo "Opcion desconocida: $a"; exit 1 ;; esac; done
echo "Workspace: ${HOST:-?}  (perfil $P, usuario $ME)"
echo "Se va a BORRAR:"
echo "  1. Catalogo migracion_dwh (CASCADE: todas sus tablas, vistas, procedimientos y volumenes)"
if [ $SOLO_DATOS = 1 ]; then echo "  2. (NO se borra) carpeta $W: se conservan el kit y los Migration Projects"
else echo "  2. Carpeta $W (incluye los Migration Projects de proyectos/: habra que rehacerlos en la UI)"; fi
echo "  3. Skills migracion-teradata y migracion-oracle"
if [ $SI = 0 ]; then
  read -r -p "Escribe BORRAR para continuar: " R
  [ "$R" = "BORRAR" ] || { echo "Cancelado. No se ha borrado nada."; exit 1; }
fi
PROFILE="$P" setup/skill_off.sh >/dev/null 2>&1; echo "OK skills quitadas"
if databricks catalogs get migracion_dwh --profile "$P" >/dev/null 2>&1; then
  databricks catalogs delete migracion_dwh --force --profile "$P" && echo "OK catalogo migracion_dwh borrado"
else echo "-- el catalogo migracion_dwh no existia"; fi
if [ $SOLO_DATOS = 1 ]; then echo "-- carpeta $W conservada (--solo-datos)"
elif databricks workspace get-status "$W" --profile "$P" >/dev/null 2>&1; then
  databricks workspace delete "$W" --recursive --profile "$P" && echo "OK carpeta $W borrada"
else echo "-- la carpeta $W no existia"; fi
if [ $SOLO_DATOS = 1 ]; then echo "Hecho. Para montarlo otra vez: setup/recrear_todo.sh --solo-datos"
else echo "Hecho. Para montarlo otra vez: setup/recrear_todo.sh"; fi
