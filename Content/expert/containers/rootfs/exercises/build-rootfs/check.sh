set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/rootfs-user
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
user=$(sed -n 's/^user=//p' "$rec")
uid=$(sed -n 's/^uid=//p' "$rec")
root=$LEARNER_HOME/lessons/rootfs/rootfs

[ -d "$root" ] || fail "There's no folder ~/lessons/rootfs/rootfs yet. Build the root filesystem there."
for d in proc sys dev; do
    [ -d "$root/$d" ] || fail "The rootfs has no $d directory. Runtimes mount the kernel's /proc, /sys and /dev onto empty directories with these names."
done

out=$(timeout 10 chroot "$root" /bin/sh -c 'echo ok' 2>&1) || {
    if [ -L "$root/bin/sh" ] && [ ! -e "$root/bin/sh" ]; then
        fail "/bin/sh in the rootfs is a symbolic link to $(readlink "$root/bin/sh"). Inside the chroot that path must exist: create the links with chroot, not from outside."
    fi
    fail "chroot can't run /bin/sh in ~/lessons/rootfs/rootfs. Does bin/ hold busybox and links to it (bin/sh, bin/ls, ...)?"
}
[ "$out" = ok ] || fail "/bin/sh runs, but it printed \"$out\" instead of ok."
timeout 10 chroot "$root" /bin/ls / >/dev/null 2>&1 || fail "/bin/sh works, but /bin/ls doesn't. Install all BusyBox applet links with busybox --install -s."

out=$(timeout 10 chroot --userspec="$uid:$uid" "$root" /bin/sh -c 'echo ok; id -un' 2>&1)
got=$(printf '%s\n' "$out" | sed -n 2p)
if [ "$got" != "$user" ]; then
    fail "Running as uid $uid inside the rootfs should show the name $user, but id -un says \"${got:-nothing}\". Put a line for $user (uid $uid) in the rootfs's own /etc/passwd."
fi
pass "The rootfs works: sudo chroot --userspec=$uid:$uid runs /bin/sh as $user, a name that exists only in that directory's /etc/passwd."
