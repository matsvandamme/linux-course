set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/by-hand-limits
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
name=$(sed -n 's/^cgroup=//p' "$rec")
mem=$(sed -n 's/^memory.max=//p' "$rec")
pids=$(sed -n 's/^pids.max=//p' "$rec")
want_mem=$(( ${mem%M} * 1048576 ))
dir=/sys/fs/cgroup/$name
root=$LEARNER_HOME/lessons/by-hand/rootfs
[ -d "$root" ] || fail "~/lessons/by-hand/rootfs is missing. Use Reset Lesson to rebuild it."
rootid=$(stat -c %d:%i "$root")
init_pidns=$(readlink /proc/1/ns/pid)

[ -d "$dir" ] || fail "There's no cgroup $name under /sys/fs/cgroup yet (is /sys/fs/cgroup writable? Is the name spelled like in limits.txt?)."
[ -f "$dir/memory.max" ] && [ -f "$dir/pids.max" ] || fail "$name exists, but the memory and pids controllers aren't enabled for it. Enable them in the parent's cgroup.subtree_control, after moving the lab's processes into a leaf."
got_mem=$(cat "$dir/memory.max")
got_pids=$(cat "$dir/pids.max")
[ "$got_mem" = "$want_mem" ] || fail "$name has memory.max $got_mem bytes, but limits.txt asks for $mem ($want_mem bytes)."
[ "$got_pids" = "$pids" ] || fail "$name has pids.max $got_pids, but limits.txt asks for $pids."

# A container process: the rootfs is its root, it is in its own PID namespace, and it lives in the cgroup.
seen=0
inside=0
for d in /proc/[0-9]*; do
    [ "$(stat -L -c %d:%i "$d/root" 2>/dev/null)" = "$rootid" ] || continue
    ns=$(readlink "$d/ns/pid" 2>/dev/null) || continue
    [ -n "$ns" ] && [ "$ns" != "$init_pidns" ] || continue
    seen=1
    cgpath=$(sed -n 's/^0:://p' "$d/cgroup" 2>/dev/null)
    if [ "$cgpath" = "/$name" ]; then
        inside=1
        break
    fi
    other=$cgpath
done
if [ "$seen" = 0 ]; then
    fail "The limits are set, but no container runs in them. Start one rooted in ~/lessons/by-hand/rootfs with unshare --pid --fork ..., and leave it running."
fi
if [ "$inside" = 0 ]; then
    fail "A container runs, but in the cgroup ${other:-unknown}, not /$name. Write a PID into $name/cgroup.procs before the container starts, or write the container's PID there."
fi
pass "The container is inside $name: at most $mem of memory and $pids processes, enforced by the kernel."
