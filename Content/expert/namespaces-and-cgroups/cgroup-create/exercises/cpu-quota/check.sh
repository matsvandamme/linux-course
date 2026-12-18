set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/cgroup-create-cpu
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
name=$(sed -n 's/^cgroup=//p' "$rec")
want=$(sed -n 's/^cpu.max=//p' "$rec")
dir=/sys/fs/cgroup/$name

[ -d "$dir" ] || fail "There's no cgroup $name under /sys/fs/cgroup yet (is /sys/fs/cgroup writable? Is the name spelled like in cpu-task.txt?)."
[ -f "$dir/cpu.max" ] || fail "$name exists but has no cpu.max: the cpu controller isn't enabled for it. Enable it in the parent's cgroup.subtree_control (after moving the container's processes into a leaf)."
got=$(tr -s ' ' < "$dir/cpu.max")
[ "$got" = "$want" ] || fail "$name has cpu.max \"$got\", but the task says \"$want\"."
procs=$(cat "$dir/cgroup.procs" 2>/dev/null)
[ -n "$procs" ] || fail "cpu.max is right, but no process is running in $name. Move a busy process into it by writing its PID to $name/cgroup.procs."

# The process must really be burning CPU, not just sleeping in the group.
used0=$(awk '$1 == "usage_usec" { print $2 }' "$dir/cpu.stat")
sleep 1.5
used1=$(awk '$1 == "usage_usec" { print $2 }' "$dir/cpu.stat")
throttled=$(awk '$1 == "nr_throttled" { print $2 }' "$dir/cpu.stat")
quota=${want%% *}
period=${want##* }
if [ "$(( used1 - used0 ))" -le 0 ]; then
    fail "$name holds a process, but it used no CPU in the last second. Put a busy loop in it, not a sleep."
fi
if [ "$throttled" -le 0 ]; then
    fail "A process is running in $name, but the group was never throttled yet. Is the process really busy?"
fi
pass "$name is limited to $quota of every $period microseconds and its busy process was throttled $throttled times."
