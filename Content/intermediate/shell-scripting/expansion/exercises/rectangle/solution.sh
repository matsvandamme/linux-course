set -euo pipefail
f=/home/learner/lessons/expansion/rect.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# rect.sh WIDTH [HEIGHT]: area and perimeter of a rectangle (a square without HEIGHT).
width=${1:?usage: rect.sh WIDTH [HEIGHT]}
height=${2:-$width}
echo "area=$(( width * height )) perimeter=$(( 2 * (width + height) ))"
SCRIPT
chmod +x "$f"
