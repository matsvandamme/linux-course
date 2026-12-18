set -euo pipefail
sh -c 'python3 -c "x = b\"x\" * (1 << 30)"' || true
awk '$1 == "oom_kill" { print $2 }' /sys/fs/cgroup/memory.events > /home/learner/lessons/cgroup-limits/oom-kill.txt
