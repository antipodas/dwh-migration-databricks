#!/bin/bash
# Usage: PROFILE=<CLI profile> WAREHOUSE=<SQL warehouse id> setup/run.sh file.sql [file2.sql ...]
cd "$(dirname "$0")/.."
for f in "$@"; do
  echo "### $f"
  uv run -q --with databricks-sdk python setup/run_sql.py --profile "${PROFILE:?Set PROFILE=<Databricks CLI profile>}" --warehouse "${WAREHOUSE:?Set WAREHOUSE=<SQL warehouse id>}" "$f" || exit 1
done
