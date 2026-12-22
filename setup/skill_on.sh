#!/bin/bash
# Installs a migration skill for Genie Code.
# Usage: PROFILE=<profile> setup/skill_on.sh teradata | oracle | all
#   By default it installs the skill as a PERSONAL skill (only for you): /Users/<your user>/.assistant/skills/<skill>/SKILL.md
#   (this is the same as Genie Code -> Settings -> Skills -> Add skill).
#   SCOPE=workspace setup/skill_on.sh ...  -> installs it for the WHOLE workspace: /Workspace/.assistant/skills/<skill>/SKILL.md
set -e
cd "$(dirname "$0")/.."
P="${PROFILE:?Set PROFILE=<Databricks CLI profile>}"
ME=$(databricks current-user me --profile "$P" -o json | python3 -c "import sys,json;print(json.load(sys.stdin)['userName'])")
if [ "${SCOPE:-user}" = "workspace" ]; then BASE=/Workspace/.assistant/skills; else BASE="/Users/$ME/.assistant/skills"; fi
case "$1" in
  teradata) SK=(migration-teradata) ;;
  oracle)   SK=(migration-oracle) ;;
  all)      SK=(migration-teradata migration-oracle) ;;
  *) echo "Usage: $0 teradata|oracle|all"; exit 1 ;;
esac
for s in "${SK[@]}"; do
  databricks workspace mkdirs "$BASE/$s" --profile "$P"
  databricks workspace import "$BASE/$s/SKILL.md" --file "skills/$s/SKILL.md" --format AUTO --overwrite --profile "$P"
  echo "Skill $s INSTALLED at $BASE/$s/SKILL.md"
done
