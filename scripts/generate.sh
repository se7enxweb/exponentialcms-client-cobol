#!/usr/bin/env bash
# Generates copy/*.cpy and src/expcobol_gen.[ch] from schema/exponential-$CONTRACT.openapi.json and scripts/layout.json
# (scripts/generate.py). Never edit the generated files: change the generator or layout.json and run this again.
set -euo pipefail
cd "$(dirname "$0")/.."
# CONTRACT=core|extended picks the kernel document (scripts/sync-contract.sh); default core
export CONTRACT=${CONTRACT:-core}
case "$CONTRACT" in core|extended) ;; *) echo "FAIL CONTRACT=$CONTRACT: use core or extended" >&2; exit 1 ;; esac
python3 scripts/generate.py
