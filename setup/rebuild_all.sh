#!/bin/bash
# BUILDS THE DEMO FROM SCRATCH (~20 min). Idempotent: if it already exists, it is rebuilt.
# Uploads the kit, creates the synthetic data, deploys the converted code, runs the chains, prepares Measure and Move
# and ends by checking the reconciliations.
# It does NOT create the Migration Projects (they can only be created from the UI): see DEMO_SCRIPT.md, PART 2.
# Usage: PROFILE=<profile> WAREHOUSE=<SQL warehouse id> setup/rebuild_all.sh
#        ... setup/rebuild_all.sh --data-only   (does not upload the kit again: keeps the folder and the Migration Projects)
set -e
cd "$(dirname "$0")/.."
P="${PROFILE:?Set PROFILE=<Databricks CLI profile>}"; : "${WAREHOUSE:?Set WAREHOUSE=<SQL warehouse id>}"
ME=$(databricks current-user me --profile "$P" -o json | python3 -c "import sys,json;print(json.load(sys.stdin)['userName'])")
W="/Users/$ME/migration-partners"
DATA_ONLY=0; [ "$1" = "--data-only" ] && DATA_ONLY=1
LOG="/tmp/rebuild_demo_$(date +%H%M%S).log"
echo "Full log in $LOG"
step() { echo; echo "=== [$(date +%H:%M:%S)] $1"; }

# Cost: the demo does not create the warehouse, it only starts it. Warn if it does not stop by itself (auto stop 0 = never, or more than 10 min).
cost_check() {
  local a
  a=$(databricks warehouses get "$WAREHOUSE" --profile "$P" -o json 2>/dev/null | python3 -c "import sys,json;print(json.load(sys.stdin).get('auto_stop_mins','?'))" 2>/dev/null) || true
  if [ -z "$a" ] || [ "$a" = "?" ]; then echo "COST WARNING: cannot read the auto stop of warehouse $WAREHOUSE. Check it in the UI."
  elif [ "$a" = 0 ] || [ "$a" -gt 10 ]; then echo "COST WARNING: warehouse $WAREHOUSE stops after $a min idle (0 = never). Set Auto stop to 10 min in the warehouse settings (UI)."
  fi
}
step "1/8 Starting warehouse $WAREHOUSE"
databricks warehouses start "$WAREHOUSE" --profile "$P" >/dev/null 2>&1 || true
cost_check

if [ $DATA_ONLY = 1 ]; then
  step "2/8 (--data-only) The kit is not uploaded: the folder $W and the Migration Projects are kept"
  databricks workspace get-status "$W" --profile "$P" >/dev/null 2>&1 || { echo "ERROR: $W does not exist. Run without --data-only."; exit 1; }
else
step "2/8 Uploading the kit to $W"
databricks workspace import-dir . "$W" --profile "$P" --overwrite >>"$LOG" 2>&1
fi
for d in projects converted/rehearsal_td converted/backup_td converted/backup_ora converted/live_td converted/cursor converted/cursor_no_skill; do
  databricks workspace mkdirs "$W/$d" --profile "$P"
done

step "3/8 Oracle: data, converted code and daily chain (~10 min, no output is normal)"
setup/run.sh setup/01_setup_staging_data.sql converted_backup/0[1-9]_*.sql setup/02_enable_catalog_commits.sql \
             validation/00_run_chain.sql >>"$LOG" 2>&1

step "4/8 Teradata: data, reference code and monthly chain"
setup/run.sh setup/03_setup_staging_teradata.sql converted_reference_teradata/0*.sql \
             validation/02_run_chain_teradata.sql >>"$LOG" 2>&1

step "5/8 Oracle cursor: bonus tables and versions A (literal) and B (set-based)"
setup/run.sh rewrite_oracle_cursor/00_bonus_table.sql rewrite_oracle_cursor/01_literal_translation.sql \
             rewrite_oracle_cursor/02_set_based_rewrite.sql setup/04_bonus_catalog_commits.sql >>"$LOG" 2>&1

step "6/8 Step 1 · Measure: synthetic query log and code on the volume"
setup/run.sh measure/00_setup_measure.sql >>"$LOG" 2>&1
PROFILE="$P" measure/upload_code.sh >>"$LOG" 2>&1

step "7/8 Step 5 · Move: source extracts and manifest"
setup/run.sh move/00_setup_extracts.sql >>"$LOG" 2>&1

step "8/8 Checking: Oracle and Teradata reconciliation"
OUT=$(setup/run.sh validation/01_reconciliation.sql validation/03_reconciliation_teradata.sql 2>&1); echo "$OUT" >>"$LOG"
OK=$(echo "$OUT" | grep -cE '\| OK( \(tolerance\))?$' || true)
KO=$(echo "$OUT" | grep -cE '\| KO$' || true)
echo "$OUT" | grep -E '\| (OK|KO|OK \(tolerance\))$'
echo
if [ "$KO" = "0" ] && [ "$OK" -ge 20 ]; then
  echo "READY: $OK checks OK and 0 KO."
else
  echo "ATTENTION: $OK OK and $KO KO. See the log: $LOG"; exit 1
fi
echo "Missing (UI only): creating the Migration Projects, see DEMO_SCRIPT.md, PART 2 (steps 2.1 to 2.6)."
