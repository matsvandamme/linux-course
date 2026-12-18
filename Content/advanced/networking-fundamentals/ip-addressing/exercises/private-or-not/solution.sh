set -euo pipefail
ws=/home/learner/lessons/ip-addressing
awk -F. '$1 == 10 || ($1 == 172 && $2 >= 16 && $2 <= 31) || ($1 == 192 && $2 == 168)' \
    "$ws/addresses.txt" > "$ws/private.txt"
