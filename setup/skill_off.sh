#!/bin/bash
# Removes the migration skills (from your personal folder and, if present, from the workspace one).
# Usage: setup/skill_off.sh            (removes both)
#        setup/skill_off.sh teradata | oracle
cd "$(dirname "$0")/.."
P="${PROFILE:?Set PROFILE=<Databricks CLI profile>}"
ME=$(databricks current-user me --profile "$P" -o json | python3 -c "import sys,json;print(json.load(sys.stdin)['userName'])")
case "$1" in
  teradata) SK=(migration-teradata) ;;
  oracle)   SK=(migration-oracle) ;;
  ""|all)   SK=(migration-teradata migration-oracle) ;;
  *) echo "Usage: $0 [teradata|oracle|all]"; exit 1 ;;
esac
for s in "${SK[@]}"; do
  for BASE in "/Users/$ME/.assistant/skills" /Workspace/.assistant/skills; do
    databricks workspace delete "$BASE/$s" --recursive --profile "$P" 2>/dev/null && echo "Skill $s REMOVED from $BASE"
  done
done
echo "Done."
