#!/bin/bash
# Fails if view code uses raw sizes or colours instead of DesignSystem tokens (docs/DESIGN.md §2).
# Zero is allowed (e.g. `spacing: 0`); everything else must come from Spacing, Radius, Layout, etc.
set -euo pipefail
cd "$(dirname "$0")/.."
patterns=(
    '\.padding\((\.[a-zA-Z]+, )?[1-9][0-9.]*\)'
    'spacing: [1-9][0-9.]*'
    'cornerRadius: [1-9][0-9.]*'
    '(min|max|ideal)?([Ww]idth|[Hh]eight): [1-9][0-9.]*'
    'lineWidth: [1-9][0-9.]*'
    'Color\((red|white|hue): *[0-9.]'
    'Color\(hex'
    '"#[0-9A-Fa-f]{6}"'
    '\.font\(\.system\(size:'
    'NSColor\((red|calibratedRed|srgbRed|deviceRed):'
)
status=0
for pattern in "${patterns[@]}"; do
    if matches=$(grep -rnE --include='*.swift' "$pattern" App); then
        echo "$matches"
        status=1
    fi
done
if [ $status -eq 0 ]; then echo "✔ No raw sizes or colours in App/"; else echo "✘ Use DesignSystem tokens instead of the literals above."; fi
exit $status
