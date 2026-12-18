set -euo pipefail
srv=/home/learner/lessons/disk-usage/srv
# The largest allocated size wins: du counts blocks, not apparent size.
hog=$(find "$srv" -type f -exec du -k {} + | sort -n | awk 'END { $1 = ""; sub(/^ /, ""); print }')
[ -n "$hog" ]
rm -- "$hog"
