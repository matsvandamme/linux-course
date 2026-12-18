set -euo pipefail
timeout 4 sh -c 'while :; do :; done' || true
awk '$1 == "nr_throttled" { print $2 }' /sys/fs/cgroup/cpu.stat > /home/learner/lessons/cgroup-limits/nr-throttled.txt
