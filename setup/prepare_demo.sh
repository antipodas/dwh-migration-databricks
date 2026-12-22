#!/bin/bash
# GETS THE DEMO READY TO START (run at T-30 min and after each rehearsal). ~1 min.
#   - starts the warehouse
#   - removes the skills (live you install the Teradata one)
#   - empties what step 5 · Move creates (so that the COPY INTO loads live)
#   - checks that the data, the deployed code and the extracts are there
# Usage: PROFILE=<profile> WAREHOUSE=<SQL warehouse id> setup/prepare_demo.sh
cd "$(dirname "$0")/.."
P="${PROFILE:?Set PROFILE=<Databricks CLI profile>}"; : "${WAREHOUSE:?Set WAREHOUSE=<SQL warehouse id>}"
# Cost: the demo does not create the warehouse, it only starts it. Warn if it does not stop by itself (auto stop 0 = never, or more than 10 min).
cost_check() {
  local a
  a=$(databricks warehouses get "$WAREHOUSE" --profile "$P" -o json 2>/dev/null | python3 -c "import sys,json;print(json.load(sys.stdin).get('auto_stop_mins','?'))" 2>/dev/null) || true
  if [ -z "$a" ] || [ "$a" = "?" ]; then echo "COST WARNING: cannot read the auto stop of warehouse $WAREHOUSE. Check it in the UI."
  elif [ "$a" = 0 ] || [ "$a" -gt 10 ]; then echo "COST WARNING: warehouse $WAREHOUSE stops after $a min idle (0 = never). Set Auto stop to 10 min in the warehouse settings (UI)."
  fi
}
echo "1/4 Starting the warehouse..."
databricks warehouses start "$WAREHOUSE" --profile "$P" >/dev/null 2>&1 || true
cost_check
echo "2/4 Removing skills..."
PROFILE="$P" setup/skill_off.sh >/dev/null 2>&1
echo "3/4 Resetting step 5 (Move)..."
T=$(mktemp /tmp/prep_XXXX); mv "$T" "$T.sql"; T="$T.sql"
cat > "$T" <<'SQL'
DROP SCHEMA IF EXISTS dwh_migration.edw_load CASCADE;
DROP TABLE IF EXISTS dwh_migration.landing.load_controls;
SQL
setup/run.sh "$T" >/dev/null 2>&1 || { echo "ERROR while resetting: does catalog dwh_migration exist? (if not: setup/rebuild_all.sh --data-only)"; exit 1; }
echo "4/4 Checking..."
cat > "$T" <<'SQL'
SELECT 'staging customers Oracle (5000)' AS item, CAST(COUNT(*) AS STRING) AS value FROM dwh_migration.dwh_stg.stg_customers
UNION ALL SELECT 'procedure literal cursor (A)', CAST(COUNT(*) AS STRING) FROM dwh_migration.information_schema.routines WHERE routine_name = 'pkg_bonus_p_recalc_bonus_literal'
UNION ALL SELECT 'procedure set-based (B)', CAST(COUNT(*) AS STRING) FROM dwh_migration.information_schema.routines WHERE routine_name = 'pkg_bonus_p_recalc_bonus'
UNION ALL SELECT 'usage_monthly rows Teradata', CAST(COUNT(*) AS STRING) FROM dwh_migration.edw_mkt.usage_monthly
UNION ALL SELECT 'queries in the source log (Measure)', CAST(COUNT(*) AS STRING) FROM dwh_migration.source_meta.source_query_log
UNION ALL SELECT 'tables in the manifest (Move, 5)', CAST(COUNT(*) AS STRING) FROM dwh_migration.landing.extraction_manifest
SQL
OUT=$(setup/run.sh "$T" 2>&1); rm -f "$T"
echo "$OUT" | grep -E '^\s+.* \| ' | grep -v 'item | value'
if echo "$OUT" | grep -q FAILED; then echo "ATTENTION: something is missing. Run setup/rebuild_all.sh --data-only"; exit 1; fi
echo
echo "READY TO START. Now open the 10 tabs (DEMO_SCRIPT.md, PART 3, step 3.2)."
