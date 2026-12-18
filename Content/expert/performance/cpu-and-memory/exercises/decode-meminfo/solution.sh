set -euo pipefail
ws=/home/learner/lessons/cpu-and-memory
awk '
    /^MemTotal:/ { t = $2 } /^MemAvailable:/ { a = $2 } /^Buffers:/ { b = $2 } /^Cached:/ { c = $2 }
    /^SReclaimable:/ { s = $2 } /^SwapTotal:/ { st = $2 } /^SwapFree:/ { sf = $2 }
    END { printf "used=%d\nbuffcache=%d\nswapused=%d\n", t - a, b + c + s, st - sf }' "$ws/meminfo.txt" > "$ws/meminfo-answer.txt"
