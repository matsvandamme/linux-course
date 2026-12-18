set -euo pipefail
ws=/home/learner/lessons/filesystem-internals
debugfs -R 'stat /projects/plan.txt' "$ws/office.img" 2>/dev/null | awk '/^Inode:/ { print $2; exit }' > "$ws/inode.txt"
