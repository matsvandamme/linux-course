set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace cgroup-limits
rec=/var/lib/linuxcourse/namespaces-and-cgroups
install -d -m 700 /var/lib/linuxcourse "$rec"
# The counters only ever grow. Remember where they stand now, so that the check can tell
# that the learner moved them.
if [ ! -f "$rec/limits-throttled" ]; then
    awk '$1 == "nr_throttled" { print $2 }' /sys/fs/cgroup/cpu.stat > "$rec/limits-throttled"
    chmod 600 "$rec/limits-throttled"
fi
