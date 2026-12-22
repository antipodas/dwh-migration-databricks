#!/bin/bash
# DELETES EVERYTHING the demo created in the workspace, and only that:
#   1. the orchestration job, if someone deployed it by hand (fixed name, see converted_backup/10)
#   2. the skills migration-teradata and migration-oracle (personal folder and, if present, the workspace one)
#   3. the dwh_migration catalog with CASCADE (tables, views, procedures, functions and volumes)
#   4. the folder /Users/<your user>/migration-partners (kit, conversions and Migration Projects in projects/)
# NEVER touches: the warehouse (the demo does not create it; if you set WAREHOUSE it only checks whether it is on),
# other catalogs, other folders or other skills.
#
# Usage:
#   PROFILE=<profile> setup/teardown.sh --dry-run    read-only (no changes): lists what is left
#                                                    and whether it bills while idle. Use it for "is anything still billing?"
#   PROFILE=<profile> setup/teardown.sh              lists, asks you to type DELETE, deletes and checks
#   PROFILE=<profile> setup/teardown.sh --yes        same, without asking
#   ... --data-only   deletes catalog, job and skills; KEEPS the folder and the Migration Projects
#   WAREHOUSE=<id>    (optional) checks the state of that warehouse and warns if it bills while idle
# Exit codes: 0 all good (in --dry-run: full check) · 1 cancelled, leftovers or failures
#             · 2 query error (nothing is assumed: the script aborts)
cd "$(dirname "$0")/.."
P="${PROFILE:?Set PROFILE=<Databricks CLI profile>}"
CAT=dwh_migration
JOB=dwh_core_pkg_orchestration_daily_chain

DRY=0; YES=0; DATA_ONLY=0
for a in "$@"; do
  case "$a" in
    --dry-run) DRY=1 ;;
    --yes) YES=1 ;;
    --data-only) DATA_ONLY=1 ;;
    *) echo "Unknown option: $a"; echo "Usage: $0 [--dry-run] [--yes] [--data-only]"; exit 1 ;;
  esac
done

ME=$(databricks current-user me --profile "$P" -o json 2>/dev/null | python3 -c "import sys,json;print(json.load(sys.stdin)['userName'])" 2>/dev/null) \
  || { echo "ERROR: cannot read the user with profile $P. Check the authentication of that profile."; exit 2; }
HOST=$(databricks auth describe --profile "$P" 2>/dev/null | grep -m1 -i host | awk '{print $NF}')
W="/Users/$ME/migration-partners"
SK_USER="/Users/$ME/.assistant/skills"
SK_WS="/Workspace/.assistant/skills"
SKILLS=(migration-teradata migration-oracle)

NOTFOUND_RE="does not exist|doesn't exist|RESOURCE_DOES_NOT_EXIST|NOT_FOUND|Not Found"

# qry COMMAND...: runs the command with -o json. Leaves the output in QOUT and the error in QERR.
# Returns 0 = ok · 1 = the resource does not exist · 2 = unexpected error (never treated as "does not exist").
qry() {
  local o e rc
  o=$(mktemp); e=$(mktemp)
  "$@" -o json >"$o" 2>"$e"; rc=$?
  QOUT=$(cat "$o"); QERR=$(cat "$e"); rm -f "$o" "$e"
  [ $rc -eq 0 ] && return 0
  if printf '%s\n%s' "$QERR" "$QOUT" | grep -qiE "$NOTFOUND_RE"; then return 1; fi
  return 2
}
# must COMMAND...: like qry, but an unexpected error aborts the script.
must() {
  qry "$@"; local r=$?
  if [ $r -eq 2 ]; then
    echo "ERROR querying: $*" >&2; printf '%s\n%s\n' "$QERR" "$QOUT" >&2
    echo "ABORTED by a query error. Nothing is assumed: check the error above." >&2
    exit 2
  fi
  return $r
}
# run_del LABEL COMMAND...: deletes; if it was already gone, counts it as tolerated; if it fails, counts it as a failure.
DEL_OK=0; DEL_GONE=0; DEL_FAIL=0
run_del() {
  local label=$1; shift
  local e rc; e=$(mktemp)
  "$@" >/dev/null 2>"$e"; rc=$?
  if [ $rc -eq 0 ]; then echo "OK $label"; DEL_OK=$((DEL_OK+1))
  elif grep -qiE "$NOTFOUND_RE" "$e"; then echo "-- $label: already gone"; DEL_GONE=$((DEL_GONE+1))
  else echo "FAILURE $label: $(cat "$e")"; DEL_FAIL=$((DEL_FAIL+1)); fi
  rm -f "$e"
}
# py CODE: python3 with the helper L(): accepts a list or an object that contains a list ({"tables":[...]}).
py() { python3 -c "import sys,json
def L(d): return d if isinstance(d,list) else next((v for v in d.values() if isinstance(v,list)),[])
$1" 2>/dev/null; }

# Workspace state (read-only). Fills the variables used by show() and delete_all().
inventory() {
  JOB_LINES=""; CAT_EXISTS=0; CAT_INFO=""; NSCH=0; NTAB=0; NVOL=0
  W_EXISTS=0; SK_LINES=(); SK_WS_UNKNOWN=0; WH_LINE=""; WH_BILLS=0; WH_STATE=""
  local r s out

  must databricks jobs list --name "$JOB" --profile "$P"
  JOB_LINES=$(printf '%s' "$QOUT" | py "
import sys,json
d=json.load(sys.stdin); d=d.get('jobs',[]) if isinstance(d,dict) else d
for j in d:
    s=j.get('settings') or {}
    if s.get('name', j.get('name'))!='$JOB': continue
    sch=s.get('schedule') or {}
    print(j['job_id'], sch.get('pause_status','NOT_SCHEDULED') if sch else 'NOT_SCHEDULED')")

  must databricks catalogs get "$CAT" --profile "$P"; r=$?
  if [ $r -eq 0 ]; then
    CAT_EXISTS=1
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
  [ $r -eq 0 ] && W_EXISTS=1

  for base in "$SK_USER" "$SK_WS"; do
    for s in "${SKILLS[@]}"; do
      qry databricks workspace get-status "$base/$s" --profile "$P"; r=$?
      if [ $r -eq 0 ]; then SK_LINES+=("$base/$s")
      elif [ $r -eq 2 ] && [ "$base" = "$SK_WS" ]; then SK_WS_UNKNOWN=1
      elif [ $r -eq 2 ]; then echo "ERROR querying $base/$s: $QERR" >&2; exit 2; fi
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
        WH_BILLS=1
        if [ "$a" = 0 ] || { [ "$a" != "?" ] && [ "$a" -gt 10 ]; }; then
          WH_LINE="ON ($st), auto stop after $a min: BILLS WHILE IDLE (it does not stop by itself)"
        else
          WH_LINE="ON ($st), auto stop after $a min: it turns itself off after that much idle time"
        fi
      else
        WH_LINE="$st, auto stop after $a min: not billing now"
      fi
      WH_STATE="$nm"
    elif [ $r -eq 1 ]; then WH_LINE="the id given in WAREHOUSE does NOT EXIST"
    else echo "ERROR querying the warehouse: $QERR" >&2; exit 2; fi
  fi
}

# Prints the inventory and leaves the count of existing items in REMAIN.
show() {
  local n=0
  echo "Workspace: ${HOST:-?}  (profile $P, user $ME)"
  echo "Demo resources that exist now:"
  while read -r jid jst; do
    [ -z "$jid" ] && continue
    n=$((n+1))
    if [ "$jst" = NOT_SCHEDULED ]; then fac="no (bills only when it runs)"; else fac="YES when it runs: scheduled ($jst), each run bills"; fi
    echo "  [job]      $JOB (job_id $jid)          bills while idle: $fac"
  done <<< "$JOB_LINES"
  if [ $CAT_EXISTS = 1 ]; then
    n=$((n+1))
    po=""; [ "$CAT_INFO" = ENABLE ] && po=" · Predictive Optimization is on (maintenance may be billed)"
    echo "  [catalog]  $CAT: $NSCH schemas, $NTAB tables/views, $NVOL volumes, plus procedures and functions   bills while idle: no (storage only)$po"
  fi
  for p in "${SK_LINES[@]}"; do n=$((n+1)); echo "  [skill]    $p   bills while idle: no"; done
  [ $SK_WS_UNKNOWN = 1 ] && echo "  [skill]    $SK_WS/migration-*: cannot be checked with this user (no read permission?)"
  if [ $W_EXISTS = 1 ]; then
    n=$((n+1))
    if [ $DATA_ONLY = 1 ]; then tag="KEPT (--data-only)"; else tag="to delete"; fi
    echo "  [folder]   $W ($tag; includes the kit, the conversions and the Migration Projects in projects/)   bills while idle: no"
  fi
  if [ -n "${WAREHOUSE:-}" ]; then
    echo "  [warehouse] ${WH_STATE:-$WAREHOUSE} · $WH_LINE   (the demo does not create it: it is NOT deleted)"
  else
    echo "  [warehouse] not checked: set WAREHOUSE=<id> to see whether it is on (the demo does not create warehouses)"
  fi
  echo "  Migration Projects: they cannot be listed from the CLI. If they were saved inside $W, they are deleted with the folder; check the UI."
  REMAIN=$n
}

# ---------------------------------------------------------------- DRY-RUN (read-only)
if [ $DRY = 1 ]; then
  inventory
  show
  echo
  if [ $REMAIN = 0 ] && [ $WH_BILLS = 0 ]; then
    echo "CLEAN: no demo resource is left in this workspace."
  else
    [ $REMAIN -gt 0 ] && echo "$REMAIN demo resource(s) REMAIN. To delete them: setup/teardown.sh"
    [ $WH_BILLS = 1 ] && echo "WARNING: warehouse $WAREHOUSE is on. Turn it off in the UI if you are not using it."
  fi
  echo "(--dry-run: nothing was changed)"
  exit 0
fi

# ---------------------------------------------------------------- DELETE
inventory
echo "About to DELETE (in this order: job, skills, catalog, folder):"
show
echo
if [ $REMAIN = 0 ]; then
  echo "Nothing from the demo is left to delete."
  exit 0
fi
if [ $YES = 0 ]; then
  if [ ! -t 0 ]; then echo "There is no interactive terminal to confirm. Use --yes to delete without asking."; exit 1; fi
  read -r -p "Type DELETE to continue (anything else cancels): " R
  case "$R" in DELETE) ;; *) echo "Cancelled. Nothing was deleted."; exit 1 ;; esac
fi

# 1. Job: first, so that it does not trigger more runs while the rest is deleted
while read -r jid jst; do
  [ -z "$jid" ] && continue
  run_del "job $JOB (job_id $jid) deleted" databricks jobs delete "$jid" --profile "$P"
done <<< "$JOB_LINES"

# 2. Skills (they do not bill; they go before the catalog because they depend on it)
for p in "${SK_LINES[@]}"; do run_del "skill $(basename "$p") removed from $(dirname "$p")" databricks workspace delete "$p" --recursive --profile "$P"; done
[ ${#SK_LINES[@]} -gt 0 ] && [ $DEL_FAIL = 0 ] && echo "OK skills removed"

# 3. Catalog with everything inside it (tables, views, procedures, functions and volumes)
if [ $CAT_EXISTS = 1 ]; then
  run_del "catalog $CAT deleted" databricks catalogs delete "$CAT" --force --profile "$P"
else echo "-- catalog $CAT did not exist"; fi

# 4. Folder: last, so that the kit is still available if something fails earlier
if [ $DATA_ONLY = 1 ]; then echo "-- folder $W kept (--data-only)"
elif [ $W_EXISTS = 1 ]; then run_del "folder $W deleted" databricks workspace delete "$W" --recursive --profile "$P"
else echo "-- folder $W did not exist"; fi

echo
echo "SUMMARY: deleted $DEL_OK · already gone $DEL_GONE · failures $DEL_FAIL"

# Final check: everything is queried again and what is left is shown
echo "Final check:"
inventory
show
echo
if [ $REMAIN = 0 ] || { [ $DATA_ONLY = 1 ] && [ $REMAIN = 1 ] && [ $W_EXISTS = 1 ]; }; then
  if [ $DATA_ONLY = 1 ]; then echo "Done. Only the folder is left (--data-only)."; else echo "Done. Nothing from the demo is left in the workspace."; fi
  [ $WH_BILLS = 1 ] && echo "WARNING: warehouse $WAREHOUSE is still on (the demo does not manage it). Turn it off in the UI if you are not using it."
  if [ $DATA_ONLY = 1 ]; then echo "To rebuild it: setup/rebuild_all.sh --data-only"; else echo "To rebuild it: setup/rebuild_all.sh"; fi
  [ $DEL_FAIL = 0 ] && exit 0
fi
echo "ATTENTION: resources are still left or there were failures. Check the list above."
exit 1
