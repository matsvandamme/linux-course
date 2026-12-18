set -euo pipefail
ws=/home/learner/lessons/memory-pressure
before=$(awk '/^file / { print $2 }' /sys/fs/cgroup/memory.stat)
cat "$ws/data.bin" > /dev/null
after=$(awk '/^file / { print $2 }' /sys/fs/cgroup/memory.stat)
echo "file_growth_mib=$(( (after - before) >> 20 ))" > "$ws/cache.txt"
