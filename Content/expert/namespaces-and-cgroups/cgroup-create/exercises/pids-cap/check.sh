set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/cgroup-create-pids
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
name=$(sed -n 's/^cgroup=//p' "$rec")
want=$(sed -n 's/^pids.max=//p' "$rec")
dir=/sys/fs/cgroup/$name

[ -d "$dir" ] || fail "There's no cgroup $name under /sys/fs/cgroup yet (is /sys/fs/cgroup writable? Is the name spelled like in pids-task.txt?)."
[ -f "$dir/pids.max" ] || fail "$name exists but has no pids.max: the pids controller isn't enabled for it. Enable it in the parent's cgroup.subtree_control (after moving the container's processes into a leaf)."
got=$(cat "$dir/pids.max")
[ "$got" = "$want" ] || fail "$name has pids.max $got, but the task says $want."
refused=$(awk '$1 == "max" { print $2 }' "$dir/pids.events")
if [ "${refused:-0}" -le 0 ]; then
    fail "pids.max is $want, but $name has never refused a fork. Run more than $want processes inside it, then check again."
fi
pass "$name allows $want processes and has refused $refused forks: the limit works."
