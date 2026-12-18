set -euo pipefail
stress-ng --cpu 2 --timeout 8s >/dev/null 2>&1
awk '$1 == "nr_throttled" { print $2 }' /sys/fs/cgroup/cpu.stat > /home/learner/lessons/cpu-and-memory/throttled.txt
