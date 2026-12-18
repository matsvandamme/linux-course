set -euo pipefail
f=/home/learner/lessons/robust-scripts/work.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# work.sh COMMAND [ARG...]: run COMMAND inside a temporary directory that is always removed.
set -euo pipefail

if (( $# == 0 )); then
    echo "usage: work.sh COMMAND [ARG...]" >&2
    exit 2
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
echo "$tmp"
cd "$tmp"
"$@"
SCRIPT
chmod +x "$f"
