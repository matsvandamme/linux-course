set -euo pipefail
ws=/home/learner/lessons/permission-bits
for f in "$ws"/memos/memo*.txt; do
    if cat "$f" >/dev/null 2>&1; then
        touch "$ws/readable/$(basename "$f")"
    fi
done
