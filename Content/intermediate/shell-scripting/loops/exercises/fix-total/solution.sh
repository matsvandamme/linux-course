set -euo pipefail
f=/home/learner/lessons/loops/total.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# total.sh FILE: add up the whole numbers in FILE, one per line.
total=0
while read -r n || [[ -n $n ]]; do
    total=$(( total + n ))
done < "$1"
echo "total=$total"
SCRIPT
chmod +x "$f"
