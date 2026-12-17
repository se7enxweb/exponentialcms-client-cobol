#!/usr/bin/env bash
# Generates copy/*.cpy and src/expcobol_gen.[ch] from schema/exponential-core.openapi.json and scripts/layout.json
# (scripts/generate.py). Never edit the generated files: change the generator or layout.json and run this again.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/generate.py
