#!/bin/bash
# Validates the course content and runs every exercise's reference solution and check in a
# fresh, labelled course container. See docs/ARCHITECTURE.md §13.
#   scripts/verify-content.sh                  # everything (needs a running Docker engine)
#   scripts/verify-content.sh --validate-only  # structure only, no Docker
#   scripts/verify-content.sh --lesson shell-basics.navigation
set -euo pipefail
cd "$(dirname "$0")/.."
exec swift run --quiet --package-path Packages/LinuxCourseKit verify-content \
    --content Content --docker Docker "$@"
