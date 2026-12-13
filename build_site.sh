#!/bin/bash
# Rebuilds the public report after the do-files have been run.
#   1. copies the Stata graph exports from output/ into docs/figures/
#   2. prints docs/index.html to docs/report.pdf with Chrome (headless)
# Run from the project folder:  bash build_site.sh

set -e
cd "$(dirname "$0")"

mkdir -p docs/figures
cp output/fig*.png docs/figures/
echo "Copied figures:"; ls docs/figures

CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
"$CHROME" --headless=new --disable-gpu --no-pdf-header-footer \
  --virtual-time-budget=10000 \
  --print-to-pdf="$PWD/docs/report.pdf" "file://$PWD/docs/index.html" 2>/dev/null
echo "Wrote docs/report.pdf"
