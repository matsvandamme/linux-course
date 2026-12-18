set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/by-hand-hostname
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
want=$(cat "$rec")
root=$LEARNER_HOME/lessons/by-hand/rootfs
[ -d "$root" ] || fail "~/lessons/by-hand/rootfs is missing. Use Reset Lesson to rebuild it."
rootid=$(stat -c %d:%i "$root")
init_pidns=$(readlink /proc/1/ns/pid)

# A process of this container has the workspace rootfs as its root directory. (Root can look at
# the links of root's processes, which is what sudo unshare creates.)
pid=
for dir in /proc/[0-9]*; do
    p=${dir#/proc/}
    [ "$(stat -L -c %d:%i "$dir/root" 2>/dev/null)" = "$rootid" ] || continue
    pid=$p
    ns=$(readlink "$dir/ns/pid" 2>/dev/null) || continue
    [ -n "$ns" ] && [ "$ns" != "$init_pidns" ] || continue
    pid=$p
    found=1
    break
done
if [ -z "$pid" ]; then
    fail "I can't find a process that uses ~/lessons/by-hand/rootfs as its root. Start one with sudo unshare ... chroot, and leave it running."
fi
if [ -z "${found:-}" ]; then
    fail "Process $pid runs inside ~/lessons/by-hand/rootfs, but in the container's own PID namespace. Add --pid --fork to unshare."
fi

ns=$(readlink "/proc/$pid/ns/pid")
# Some process in that PID namespace must be its PID 1.
has_init=0
for dir in /proc/[0-9]*; do
    [ "$(readlink "$dir/ns/pid" 2>/dev/null)" = "$ns" ] || continue
    last=$(awk '/^NSpid:/ { print $NF }' "$dir/status" 2>/dev/null)
    [ "$last" = 1 ] && has_init=1 && break
done
[ "$has_init" = 1 ] || fail "The process in the rootfs has no PID 1 in its PID namespace. Use unshare --pid --fork."

for kind in uts mnt; do
    if [ "$(readlink "/proc/$pid/ns/$kind" 2>/dev/null)" = "$(readlink "/proc/1/ns/$kind")" ]; then
        case $kind in
            uts) fail "The container shares your container's UTS namespace, so it can't have its own hostname. Add --uts." ;;
            mnt) fail "The container shares your container's mount namespace. Add --mount (or --mount-proc=...) so that its mounts stay private." ;;
        esac
    fi
done

got=$(timeout 10 nsenter --target "$pid" --uts hostname 2>/dev/null)
if [ "$got" != "$want" ]; then
    fail "The container exists, in its own namespaces, but its hostname is \"${got:-unreadable}\" and not $want. Set it inside the UTS namespace, as hostname.txt says."
fi
if [ "$(hostname)" = "$want" ]; then
    fail "Your own container's hostname is $want too. Set the name only inside the new UTS namespace."
fi
pass "A container is running: PID 1 of its own namespace, rooted in your rootfs, and calling itself $want while this container is still $(hostname)."
