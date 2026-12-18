set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace cgroup-limits
rec=/var/lib/linuxcourse/namespaces-and-cgroups
install -d -m 700 /var/lib/linuxcourse "$rec"
# The counters only ever grow. Remember where they stand now, so that the check can tell
# that the learner moved them.
if [ ! -f "$rec/limits-oom" ]; then
    awk '$1 == "oom_kill" { print $2 }' /sys/fs/cgroup/memory.events > "$rec/limits-oom"
    chmod 600 "$rec/limits-oom"
fi
