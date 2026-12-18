set -euo pipefail
cd /sys/fs/cgroup
{
    echo "memory-mib=$(( $(cat memory.max) / 1024 / 1024 ))"
    echo "pids=$(cat pids.max)"
    echo "cpus=$(awk '{ print $1 / $2 }' cpu.max)"
} > /home/learner/lessons/cgroups-intro/limits.txt
