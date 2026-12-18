set -euo pipefail
f=/home/learner/lessons/conditions/semver.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# semver.sh VERSION: split MAJOR.MINOR.PATCH, or refuse anything else.
re='^([0-9]+)\.([0-9]+)\.([0-9]+)$'
if [[ ${1-} =~ $re ]]; then
    echo "major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]} patch=${BASH_REMATCH[3]}"
else
    echo "invalid version: ${1-}" >&2
    exit 1
fi
SCRIPT
chmod +x "$f"
