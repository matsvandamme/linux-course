set -euo pipefail
# Undo what the lesson does to the cgroup tree: kill whatever runs in the nc-* cgroups, remove them,
# give the container's own processes back to the root of the (namespaced) hierarchy, switch the
# controllers off again, and make /sys/fs/cgroup read-only as Docker mounted it.
cg=/sys/fs/cgroup
rec=/var/lib/linuxcourse/namespaces-and-cgroups
rm -f "$rec"/cgroup-create-cpu "$rec"/cgroup-create-pids

if findmnt -no OPTIONS "$cg" | grep -w rw >/dev/null; then
    # 1. Kill and remove every child cgroup except nc-init, deepest first.
    for dir in "$cg"/nc-*; do
        [ -d "$dir" ] || continue
        [ "$dir" = "$cg/nc-init" ] && continue
        echo 1 > "$dir/cgroup.kill" 2>/dev/null || true
        for _ in $(seq 50); do
            [ "$(awk '$1 == "populated" { print $2 }' "$dir/cgroup.events" 2>/dev/null)" = 1 ] || break
            sleep 0.1
        done
        find "$dir" -depth -type d -exec rmdir {} \; 2>/dev/null || true
    done
    # 2. Switch the controllers off (they can only be disabled while no child uses them).
    for c in cpu memory pids io cpuset hugetlb rdma; do
        echo "-$c" > "$cg/cgroup.subtree_control" 2>/dev/null || true
    done
    # 3. Move the container's processes (including this script) back to the root, drop nc-init.
    if [ -d "$cg/nc-init" ]; then
        for _ in 1 2 3; do
            for pid in $(cat "$cg/nc-init/cgroup.procs"); do
                echo "$pid" > "$cg/cgroup.procs" 2>/dev/null || true
            done
            rmdir "$cg/nc-init" 2>/dev/null && break
            sleep 0.2
        done
    fi
    # 4. Read-only again, as Docker mounted it.
    mount -o remount,ro,bind "$cg" 2>/dev/null || true
fi
