#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for file in install.sh lab/miro/v{3,4}/*.bash lab/miro/v4/motor/*.sh; do
  bash -n "$file"
done
python3 -m unittest discover -s tests -v
python3 tools/build_catalog.py --check
if command -v node >/dev/null; then
  node --check web/app.js
  node --check web/catalog.js
fi
