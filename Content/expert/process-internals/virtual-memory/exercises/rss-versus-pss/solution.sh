set -euo pipefail
pid=$(pgrep -o -u learner -x pi-sharer)
awk '/^Rss:/ { print "rss_kb=" $2 } /^Pss:/ { print "pss_kb=" $2 }' "/proc/$pid/smaps_rollup" > /home/learner/lessons/virtual-memory/memory.txt
