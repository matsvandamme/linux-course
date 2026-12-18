set -euo pipefail
f=/home/learner/lessons/robust-scripts/report.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# report.sh DIR: count the lines of every .log file in DIR.
dir=${1:?usage: report.sh DIR}
cd "$dir" || exit 1
total=0
for f in *.log; do
    [[ -e $f ]] || continue
    n=$(wc -l < "$f")
    echo "$f: $n lines"
    total=$((total + n))
done
echo "total: $total lines"
SCRIPT
chmod +x "$f"
