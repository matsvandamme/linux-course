set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace memory-pressure

# memory.events counters only ever grow, so remember where they stood when this exercise began.
record=/var/lib/linuxcourse/pi-oom-baseline
if [ ! -f "$record" ]; then
    install -d -m 755 /var/lib/linuxcourse
    awk '/^oom_kill / { print $2 }' /sys/fs/cgroup/memory.events > "$record"
    chmod 600 "$record"
fi
