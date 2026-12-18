set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace cpu-and-memory

# The cgroup counters only ever grow, so remember where they stood when the exercise began.
# (Recorded on every run: the check needs the value from the latest setup.)
install -d -m 700 /var/lib/linuxcourse
awk '$1 == "nr_throttled" { print $2 }' /sys/fs/cgroup/cpu.stat > /var/lib/linuxcourse/pf-cpumem-throttle-baseline
chmod 600 /var/lib/linuxcourse/pf-cpumem-throttle-baseline
