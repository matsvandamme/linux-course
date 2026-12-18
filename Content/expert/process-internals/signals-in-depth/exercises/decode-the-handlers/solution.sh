set -euo pipefail
pid=$(pgrep -o -u learner -x pi-listener)
mask=$(awk '/^SigCgt:/ { print $2 }' "/proc/$pid/status")
for i in $(seq 64); do
    if (( 0x$mask >> (i - 1) & 1 )); then kill -l "$i"; fi
done > /home/learner/lessons/signals-in-depth/caught.txt
