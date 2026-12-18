set -euo pipefail
ws=/home/learner/lessons/filesystem-internals
dumpe2fs "$ws/groups.img" 2>/dev/null | awk '/Backup superblock at/ { sub(/,$/, "", $4); print $4; exit }' > "$ws/backup.txt"
