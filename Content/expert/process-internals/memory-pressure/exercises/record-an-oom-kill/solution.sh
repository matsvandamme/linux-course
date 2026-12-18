set -euo pipefail
ws=/home/learner/lessons/memory-pressure
before=$(awk '/^oom_kill / { print $2 }' /sys/fs/cgroup/memory.events)
status=0
# Touch 600 MiB: more than memory.max (256 MiB) plus memory.swap.max (256 MiB).
python3 -c 'b = b"\x01" * (600 << 20)' 2>/dev/null || status=$?
after=$(awk '/^oom_kill / { print $2 }' /sys/fs/cgroup/memory.events)
printf 'exit_status=%s\noom_kill_before=%s\noom_kill_after=%s\n' "$status" "$before" "$after" > "$ws/oom-evidence.txt"
