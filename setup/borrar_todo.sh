#!/bin/bash
# BORRA TODO lo de la demo en el workspace, y solo lo de la demo:
#   1. el job de orquestacion, si alguien lo ha desplegado a mano (nombre fijo, ver converted_backup/10)
#   2. las skills migracion-teradata y migracion-oracle (carpeta personal y, si estan, la del workspace)
#   3. el catalogo migracion_dwh con CASCADE (tablas, vistas, procedimientos, funciones y volumenes)
#   4. la carpeta /Users/<tu usuario>/migracion-partners (kit, conversiones y Migration Projects en proyectos/)
# NO toca nunca: el warehouse (no lo crea la demo; si defines WAREHOUSE solo se comprueba si esta encendido),
# otros catalogos, otras carpetas ni otras skills.
#
# Uso:
#   PROFILE=<perfil> setup/borrar_todo.sh --dry-run    solo lectura (cero cambios): lista lo que queda
#                                                      y si factura en reposo. Sirve para "sigue algo facturando?"
#   PROFILE=<perfil> setup/borrar_todo.sh              lista, pide escribir BORRAR o DELETE, borra y comprueba
#   PROFILE=<perfil> setup/borrar_todo.sh --yes        igual pero sin preguntar (alias: --si)
#   ... --solo-datos   borra catalogo, job y skills; CONSERVA la carpeta y los Migration Projects
#   WAREHOUSE=<id>     (opcional) comprueba el estado de ese warehouse y avisa si factura en reposo
# Codigos de salida: 0 todo bien (en --dry-run: consulta completa) · 1 cancelado o quedan restos o fallos
#                    · 2 error de consulta (no se asume nada: se aborta)
cd "$(dirname "$0")/.."
P="${PROFILE:?Define PROFILE=<perfil de la CLI>}"
CAT=migracion_dwh
JOB=dwh_core_pkg_orquestacion_cadena_diaria

DRY=0; SI=0; SOLO_DATOS=0
for a in "$@"; do
  case "$a" in
    --dry-run) DRY=1 ;;
    --si|--yes) SI=1 ;;
    --solo-datos) SOLO_DATOS=1 ;;
    *) echo "Opcion desconocida: $a"; echo "Uso: $0 [--dry-run] [--yes|--si] [--solo-datos]"; exit 1 ;;
  esac
done

ME=$(databricks current-user me --profile "$P" -o json 2>/dev/null | python3 -c "import sys,json;print(json.load(sys.stdin)['userName'])" 2>/dev/null) \
  || { echo "ERROR: no puedo leer el usuario con el perfil $P. Revisa la autenticacion de ese perfil."; exit 2; }
HOST=$(databricks auth describe --profile "$P" 2>/dev/null | grep -m1 -i host | awk '{print $NF}')
W="/Users/$ME/migracion-partners"
SK_USER="/Users/$ME/.assistant/skills"
SK_WS="/Workspace/.assistant/skills"
SKILLS=(migracion-teradata migracion-oracle)

NOTFOUND_RE="does not exist|doesn't exist|RESOURCE_DOES_NOT_EXIST|NOT_FOUND|Not Found"

# qry ORDEN... : ejecuta el comando con -o json. Deja la salida en QOUT y el error en QERR.
# Devuelve 0 = ok · 1 = el recurso no existe · 2 = error inesperado (nunca se trata como "no existe").
qry() {
  local o e rc
  o=$(mktemp); e=$(mktemp)
  "$@" -o json >"$o" 2>"$e"; rc=$?
  QOUT=$(cat "$o"); QERR=$(cat "$e"); rm -f "$o" "$e"
  [ $rc -eq 0 ] && return 0
  if printf '%s\n%s' "$QERR" "$QOUT" | grep -qiE "$NOTFOUND_RE"; then return 1; fi
  return 2
}
# must ORDEN... : como qry, pero un error inesperado aborta el script.
must() {
  qry "$@"; local r=$?
  if [ $r -eq 2 ]; then
    echo "ERROR consultando: $*" >&2; printf '%s\n%s\n' "$QERR" "$QOUT" >&2
    echo "ABORTADO por un error de consulta. No se asume nada: revisa el error de arriba." >&2
    exit 2
  fi
  return $r
}
# run_del ETIQUETA ORDEN... : borra; si ya no estaba, lo cuenta como tolerado; si falla, lo cuenta como fallo.
DEL_OK=0; DEL_YA=0; DEL_FALLO=0
run_del() {
  local etq=$1; shift
  local e rc; e=$(mktemp)
  "$@" >/dev/null 2>"$e"; rc=$?
  if [ $rc -eq 0 ]; then echo "OK $etq"; DEL_OK=$((DEL_OK+1))
  elif grep -qiE "$NOTFOUND_RE" "$e"; then echo "-- $etq: ya no existia"; DEL_YA=$((DEL_YA+1))
  else echo "FALLO $etq: $(cat "$e")"; DEL_FALLO=$((DEL_FALLO+1)); fi
  rm -f "$e"
}
# py CODIGO: python3 con el helper L(): acepta una lista o un objeto que contenga una lista ({"tables":[...]}).
py() { python3 -c "import sys,json
def L(d): return d if isinstance(d,list) else next((v for v in d.values() if isinstance(v,list)),[])
$1" 2>/dev/null; }

# Estado del workspace (solo lectura). Rellena las variables que usan mostrar() y borrar().
inventario() {
  JOB_LINEAS=""; CAT_EXISTE=0; CAT_INFO=""; NSCH=0; NTAB=0; NVOL=0
  W_EXISTE=0; SK_LINEAS=(); SK_WS_DESCONOCIDO=0; WH_LINEA=""; WH_FACTURA=0; WH_ESTADO=""
  local r s out

  must databricks jobs list --name "$JOB" --profile "$P"
  JOB_LINEAS=$(printf '%s' "$QOUT" | py "
import sys,json
d=json.load(sys.stdin); d=d.get('jobs',[]) if isinstance(d,dict) else d
for j in d:
    s=j.get('settings') or {}
    if s.get('name', j.get('name'))!='$JOB': continue
    sch=s.get('schedule') or {}
    print(j['job_id'], sch.get('pause_status','SIN_PROGRAMAR') if sch else 'SIN_PROGRAMAR')")

  must databricks catalogs get "$CAT" --profile "$P"; r=$?
  if [ $r -eq 0 ]; then
    CAT_EXISTE=1
    CAT_INFO=$(printf '%s' "$QOUT" | py "import sys,json;d=json.load(sys.stdin);print((d.get('effective_predictive_optimization_flag') or {}).get('value','?'))")
    must databricks schemas list "$CAT" --profile "$P"
    for s in $(printf '%s' "$QOUT" | py "import sys,json;[print(x['name']) for x in L(json.load(sys.stdin))]"); do
      NSCH=$((NSCH+1))
      must databricks tables list "$CAT" "$s" --profile "$P"
      NTAB=$((NTAB + $(printf '%s' "$QOUT" | py "import sys,json;print(len(L(json.load(sys.stdin))))")))
      must databricks volumes list "$CAT" "$s" --profile "$P"
      NVOL=$((NVOL + $(printf '%s' "$QOUT" | py "import sys,json;print(len(L(json.load(sys.stdin))))")))
    done
  fi

  must databricks workspace get-status "$W" --profile "$P"; r=$?
  [ $r -eq 0 ] && W_EXISTE=1

  for base in "$SK_USER" "$SK_WS"; do
    for s in "${SKILLS[@]}"; do
      qry databricks workspace get-status "$base/$s" --profile "$P"; r=$?
      if [ $r -eq 0 ]; then SK_LINEAS+=("$base/$s")
      elif [ $r -eq 2 ] && [ "$base" = "$SK_WS" ]; then SK_WS_DESCONOCIDO=1
      elif [ $r -eq 2 ]; then echo "ERROR consultando $base/$s: $QERR" >&2; exit 2; fi
    done
  done

  if [ -n "${WAREHOUSE:-}" ]; then
    qry databricks warehouses get "$WAREHOUSE" --profile "$P"; r=$?
    if [ $r -eq 0 ]; then
      out=$(printf '%s' "$QOUT" | py "
import sys,json
d=json.load(sys.stdin); st=d.get('state','?'); a=d.get('auto_stop_mins')
print(st, a if a is not None else '?', d.get('name',''))")
      read -r st a nm <<< "$out"
      if [ "$st" = RUNNING ] || [ "$st" = STARTING ]; then
        WH_FACTURA=1
        if [ "$a" = 0 ] || { [ "$a" != "?" ] && [ "$a" -gt 10 ]; }; then
          WH_LINEA="ENCENDIDO ($st), auto stop de $a min: FACTURA EN REPOSO (no para solo)"
        else
          WH_LINEA="ENCENDIDO ($st), auto stop de $a min: se apaga solo tras ese tiempo sin uso"
        fi
      else
        WH_LINEA="$st, auto stop de $a min: no factura ahora"
      fi
      WH_ESTADO="$nm"
    elif [ $r -eq 1 ]; then WH_LINEA="NO EXISTE el id indicado en WAREHOUSE"
    else echo "ERROR consultando el warehouse: $QERR" >&2; exit 2; fi
  fi
}

# Imprime el inventario y deja el contador de elementos existentes en RESTAN.
mostrar() {
  local n=0
  echo "Workspace: ${HOST:-?}  (perfil $P, usuario $ME)"
  echo "Recursos de la demo que existen ahora:"
  while read -r jid jst; do
    [ -z "$jid" ] && continue
    n=$((n+1))
    if [ "$jst" = SIN_PROGRAMAR ]; then fac="no (solo factura si se ejecuta)"; else fac="SI cuando corre: programado ($jst), cada ejecucion factura"; fi
    echo "  [job]      $JOB (job_id $jid)          fact. en reposo: $fac"
  done <<< "$JOB_LINEAS"
  if [ $CAT_EXISTE = 1 ]; then
    n=$((n+1))
    po=""; [ "$CAT_INFO" = ENABLE ] && po=" · Predictive Optimization activo (puede haber mantenimiento facturado)"
    echo "  [catalogo] $CAT: $NSCH esquemas, $NTAB tablas/vistas, $NVOL volumenes, mas procedimientos y funciones   fact. en reposo: no (solo almacenamiento)$po"
  fi
  for p in "${SK_LINEAS[@]}"; do n=$((n+1)); echo "  [skill]    $p   fact. en reposo: no"; done
  [ $SK_WS_DESCONOCIDO = 1 ] && echo "  [skill]    $SK_WS/migracion-*: no comprobable con este usuario (sin permiso de lectura?)"
  if [ $W_EXISTE = 1 ]; then
    n=$((n+1))
    if [ $SOLO_DATOS = 1 ]; then tag="CONSERVADA (--solo-datos)"; else tag="a borrar"; fi
    echo "  [carpeta]  $W ($tag; incluye el kit, lo convertido y los Migration Projects de proyectos/)   fact. en reposo: no"
  fi
  if [ -n "${WAREHOUSE:-}" ]; then
    echo "  [warehouse] ${WH_ESTADO:-$WAREHOUSE} · $WH_LINEA   (no lo crea la demo: NO se borra)"
  else
    echo "  [warehouse] no comprobado: define WAREHOUSE=<id> para ver si esta encendido (la demo no crea warehouses)"
  fi
  echo "  Migration Projects: no se listan desde la CLI. Si se guardaron dentro de $W, se borran con la carpeta; revisa la UI."
  RESTAN=$n
}

# ---------------------------------------------------------------- DRY-RUN (solo lectura)
if [ $DRY = 1 ]; then
  inventario
  mostrar
  echo
  if [ $RESTAN = 0 ] && [ $WH_FACTURA = 0 ]; then
    echo "LIMPIO: no queda ningun recurso de la demo en este workspace."
  else
    [ $RESTAN -gt 0 ] && echo "QUEDAN $RESTAN recurso(s) de la demo. Para borrarlos: setup/borrar_todo.sh"
    [ $WH_FACTURA = 1 ] && echo "AVISO: el warehouse $WAREHOUSE esta encendido. Apagalo desde la UI si no lo usas."
  fi
  echo "(--dry-run: no se ha cambiado nada)"
  exit 0
fi

# ---------------------------------------------------------------- BORRADO
inventario
echo "Se va a BORRAR (en este orden: job, skills, catalogo, carpeta):"
mostrar
echo
if [ $RESTAN = 0 ]; then
  echo "No queda nada de la demo que borrar."
  exit 0
fi
if [ $SI = 0 ]; then
  if [ ! -t 0 ]; then echo "No hay terminal interactiva para confirmar. Usa --yes para borrar sin preguntar."; exit 1; fi
  read -r -p "Escribe BORRAR o DELETE para continuar (cualquier otra cosa cancela): " R
  case "$R" in BORRAR|DELETE) ;; *) echo "Cancelado. No se ha borrado nada."; exit 1 ;; esac
fi

# 1. Job: primero, para que no dispare mas ejecuciones mientras se borra lo demas
while read -r jid jst; do
  [ -z "$jid" ] && continue
  run_del "job $JOB (job_id $jid) borrado" databricks jobs delete "$jid" --profile "$P"
done <<< "$JOB_LINEAS"

# 2. Skills (no facturan; van antes del catalogo porque dependen de el)
for p in "${SK_LINEAS[@]}"; do run_del "skill $(basename "$p") quitada de $(dirname "$p")" databricks workspace delete "$p" --recursive --profile "$P"; done
[ ${#SK_LINEAS[@]} -gt 0 ] && [ $DEL_FALLO = 0 ] && echo "OK skills quitadas"

# 3. Catalogo con todo lo de dentro (tablas, vistas, procedimientos, funciones y volumenes)
if [ $CAT_EXISTE = 1 ]; then
  run_del "catalogo $CAT borrado" databricks catalogs delete "$CAT" --force --profile "$P"
else echo "-- el catalogo $CAT no existia"; fi

# 4. Carpeta: al final, para que el kit siga disponible si algo falla antes
if [ $SOLO_DATOS = 1 ]; then echo "-- carpeta $W conservada (--solo-datos)"
elif [ $W_EXISTE = 1 ]; then run_del "carpeta $W borrada" databricks workspace delete "$W" --recursive --profile "$P"
else echo "-- la carpeta $W no existia"; fi

echo
echo "RESUMEN: borrados $DEL_OK · ya no estaban $DEL_YA · fallos $DEL_FALLO"

# Comprobacion final: se vuelve a consultar todo y se muestra lo que quede
echo "Comprobacion final:"
inventario
mostrar
echo
if [ $RESTAN = 0 ] || { [ $SOLO_DATOS = 1 ] && [ $RESTAN = 1 ] && [ $W_EXISTE = 1 ]; }; then
  if [ $SOLO_DATOS = 1 ]; then echo "Hecho. Queda solo la carpeta (--solo-datos)."; else echo "Hecho. No queda nada de la demo en el workspace."; fi
  [ $WH_FACTURA = 1 ] && echo "AVISO: el warehouse $WAREHOUSE sigue encendido (no lo gestiona la demo). Apagalo desde la UI si no lo usas."
  if [ $SOLO_DATOS = 1 ]; then echo "Para montarlo otra vez: setup/recrear_todo.sh --solo-datos"; else echo "Para montarlo otra vez: setup/recrear_todo.sh"; fi
  [ $DEL_FALLO = 0 ] && exit 0
fi
echo "ATENCION: siguen quedando recursos o hubo fallos. Revisa la lista de arriba."
exit 1
