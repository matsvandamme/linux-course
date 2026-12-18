set -euo pipefail
ws=/home/learner/lessons/permission-bits
word=$(awk -F': ' '{ print $2 }' "$ws/vault/note.txt")
touch "$ws/word-$word"
