set -euo pipefail
# Stop the hand-made containers, unmount anything left under the workspace, remove the ct-* cgroups
# and give the cgroup tree back as Docker mounted it, and forget the random values.
ws=/home/learner/lessons/by-hand
cg=/sys/fs/cgroup
rec=/var/lib/linuxcourse/containers

# 1. Kill every process that uses the workspace rootfs as its root, and the PID namespaces it is in.
rootid=$(stat -c %d:%i "$ws/rootfs" 2>/dev/null || true)
if [ -n "$rootid" ]; then
    nsset=" "
    for dir in /proc/[0-9]*; do
        [ "$(stat -L -c %d:%i "$dir/root" 2>/dev/null || true)" = "$rootid" ] || continue
        ns=$(readlink "$dir/ns/pid" 2>/dev/null || true)
        [ -n "$ns" ] && [ "$ns" != "$(readlink /proc/1/ns/pid)" ] && nsset="$nsset$ns "
        kill -KILL "${dir#/proc/}" 2>/dev/null || true
    done
    for dir in /proc/[0-9]*; do
        ns=$(readlink "$dir/ns/pid" 2>/dev/null || true)
        [ -n "$ns" ] || continue
        case "$nsset" in *" $ns "*) kill -KILL "${dir#/proc/}" 2>/dev/null || true ;; esac
    done
fi

# 2. Unmount whatever is mounted below the workspace, deepest first.
awk -v ws="$ws" '{ gsub(/\\040/, " ", $5) } index($5, ws "/") == 1 || $5 == ws { print $5 }' /proc/self/mountinfo | sort -r | while read -r mp; do
    umount -l "$mp" 2>/dev/null || true
done

# 3. Remove the ct-* cgroups: kill what runs in them, delete them deepest first.
if findmnt -no OPTIONS "$cg" | grep -w rw >/dev/null; then
    for dir in "$cg"/ct-*; do
        [ -d "$dir" ] || continue
        [ "$dir" = "$cg/ct-init" ] && continue
        echo 1 > "$dir/cgroup.kill" 2>/dev/null || true
        for _ in $(seq 50); do
            [ "$(awk '$1 == "populated" { print $2 }' "$dir/cgroup.events" 2>/dev/null)" = 1 ] || break
            sleep 0.1
        done
        find "$dir" -depth -type d -exec rmdir {} \; 2>/dev/null || true
    done
    # ct-init and the controllers are only undone when nobody else (the nc-* cgroups of another
    # lesson) relies on them.
    if [ -d "$cg/ct-init" ] && ! ls -d "$cg"/nc-* >/dev/null 2>&1; then
        for c in cpu memory pids io cpuset hugetlb rdma; do
            echo "-$c" > "$cg/cgroup.subtree_control" 2>/dev/null || true
        done
        for _ in 1 2 3; do
            for pid in $(cat "$cg/ct-init/cgroup.procs"); do
                echo "$pid" > "$cg/cgroup.procs" 2>/dev/null || true
            done
            rmdir "$cg/ct-init" 2>/dev/null && break
            sleep 0.2
        done
        mount -o remount,ro,bind "$cg" 2>/dev/null || true
    fi
fi
rm -f "$rec"/by-hand-hostname "$rec"/by-hand-limits
