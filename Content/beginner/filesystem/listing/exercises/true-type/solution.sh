set -euo pipefail
ws=/home/learner/lessons/listing
cd "$ws/downloads"
name=$(file * | awk -F': ' '/gzip compressed data/ { print $1 }')
[ -n "$name" ]
touch "$ws/answers/$name"
