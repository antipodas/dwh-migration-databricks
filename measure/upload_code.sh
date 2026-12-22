#!/bin/bash
# Uploads the source/ folder (legacy code) to the volume of step 1 · Measure.
# Usage: PROFILE=<CLI profile> measure/upload_code.sh
cd "$(dirname "$0")/.."
databricks fs cp -r --overwrite source dbfs:/Volumes/dwh_migration/source_meta/source_code --profile "${PROFILE:?Set PROFILE=<Databricks CLI profile>}"
databricks fs ls dbfs:/Volumes/dwh_migration/source_meta/source_code --profile "$PROFILE"
