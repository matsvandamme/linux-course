set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/initramfs
rec=/var/lib/linuxcourse/kb-initramfs-banner
img=$ws/kb.cpio.gz

[ -s "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to start it again."
banner=$(head -n 1 "$rec")
[ -f "$img" ] || fail "There's no kb.cpio.gz in ~/lessons/initramfs yet."
gzip -t "$img" 2>/dev/null || fail "kb.cpio.gz isn't a valid gzip file. Pipe cpio's output through gzip: ... | gzip > kb.cpio.gz."
magic=$(gzip -dc "$img" 2>/dev/null | head -c 6)
case $magic in
    070701|070702) ;;
    *) fail "The archive inside isn't in cpio's newc format (it should start with 070701). Use cpio -o -H newc." ;;
esac

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
chmod 755 "$tmp"
mkdir "$tmp/x"
if ! (cd "$tmp/x" && gzip -dc "$img" | cpio -idm --no-absolute-filenames >/dev/null 2>&1); then
    fail "cpio can't unpack kb.cpio.gz. Is it a complete newc archive?"
fi
t=$tmp/x

# resolve PATH inside the unpacked tree, following symlinks as the kernel would see them in rootfs
resolve() {
    python3 -I - "$t" "$1" <<'PY'
import os, sys
root, path = sys.argv[1], sys.argv[2]
cur, stack, links = [], [p for p in path.split('/') if p], 0
while stack:
    p = stack.pop(0)
    if p == '.':
        continue
    if p == '..':
        if cur:
            cur.pop()
        continue
    cand = os.path.join(root, *cur, p)
    if os.path.islink(cand):
        links += 1
        if links > 20:
            sys.exit(1)
        target = os.readlink(cand)
        if target.startswith('/'):
            cur = []
        stack = [x for x in target.split('/') if x] + stack
    else:
        cur.append(p)
real = os.path.join(root, *cur)
if os.path.isfile(real):
    print(real)
else:
    sys.exit(1)
PY
}

[ -f "$t/init" ] && [ ! -L "$t/init" ] || fail "There's no regular file named init at the top of the archive. Pack from inside the tree (cd root; find . | cpio ...), so names don't start with root/."
[ -x "$t/init" ] || fail "init isn't executable. chmod +x it before packing."
[ "$(stat -c %u "$t/init")" = 0 ] || fail "init is owned by uid $(stat -c %u "$t/init") inside the archive. Add -R 0:0 to cpio so everything is owned by root."

shebang=$(head -n 1 "$t/init")
case $shebang in
    '#!'*) ;;
    *) fail "init doesn't start with a #! line, so the kernel can't tell what runs it." ;;
esac
interp=$(printf '%s\n' "${shebang#\#!}" | awk '{ print $1 }')
case $interp in
    /*) ;;
    *) fail "The interpreter on the #! line must be an absolute path." ;;
esac
real_interp=$(resolve "$interp") ||
    fail "init's interpreter $interp isn't inside the archive. At boot the only files that exist are the ones you packed."
file -b "$real_interp" | grep 'statically linked' >/dev/null ||
    fail "init's interpreter ($interp) isn't a static program, and there's no libc in the archive to run a dynamic one."

bb=$(resolve /bin/busybox) || fail "There's no /bin/busybox in the archive."
file -b "$bb" | grep 'statically linked' >/dev/null || fail "/bin/busybox isn't static. Copy /usr/bin/busybox from busybox-static."

for d in dev proc sys; do
    [ -d "$t/$d" ] && [ ! -L "$t/$d" ] || fail "The archive has no empty directory /$d to mount on."
done
if [ "$(stat -c '%F %t:%T' "$t/dev/console" 2>/dev/null)" != "character special file 5:1" ]; then
    fail "There's no /dev/console character device (major 5, minor 1) in the archive. Create it with sudo mknod before packing."
fi

busybox sh -n "$t/init" 2>/dev/null || fail "init has a shell syntax error (busybox sh -n rejects it)."
grep -Eq '^[[:space:]]*(/bin/busybox[[:space:]]+)?mount[[:space:]].*-t[[:space:]]+proc\b' "$t/init" || fail "init doesn't mount proc (mount -t proc proc /proc)."
grep -Eq '^[[:space:]]*(/bin/busybox[[:space:]]+)?mount[[:space:]].*-t[[:space:]]+sysfs\b' "$t/init" || fail "init doesn't mount sysfs on /sys."
grep -Eq '^[[:space:]]*(/bin/busybox[[:space:]]+)?mount[[:space:]].*-t[[:space:]]+devtmpfs\b' "$t/init" || fail "init doesn't mount devtmpfs on /dev."
grep -E '^[[:space:]]*(echo|printf)[[:space:]]' "$t/init" | grep -F -- "$banner" >/dev/null || fail "init doesn't print the line from banner.txt ($banner) with echo or printf."

# Bare applet names only work once the symlinks exist; mount runs before /proc does.
has_links=no
grep -q -- '--install' "$t/init" && has_links=yes
if grep -Eq '^[[:space:]]*mount[[:space:]]' "$t/init" && [ "$has_links" = no ] && [ ! -e "$t/bin/mount" ] && [ ! -e "$t/sbin/mount" ]; then
    fail "init calls mount by its bare name, but nothing provides it: BusyBox needs /bin/busybox --install -s /bin first (or call /bin/busybox mount)."
fi

last=$(grep -Ev '^[[:space:]]*(#|$)' "$t/init" | tail -n 1)
case $last in
    exec\ *) ;;
    *) fail "The last command of init should be an exec of a shell, so process 1 never exits. It is: $last" ;;
esac
target=$(printf '%s\n' "$last" | awk '{ print $2 }')
case $target in
    /*) resolve "$target" >/dev/null || fail "init ends with exec $target, which isn't in the archive." ;;
    *) if [ "$has_links" = no ] && [ ! -e "$t/bin/$target" ] && [ ! -e "$t/sbin/$target" ]; then
           fail "init ends with exec $target by its bare name, but there's no such file in the archive. Install the BusyBox links or use /bin/busybox $target."
       fi ;;
esac
case $last in
    *sh*) ;;
    *) fail "The last line is \"$last\", which doesn't look like it starts a shell." ;;
esac
pass "That archive would unpack into rootfs, and the kernel could run /init: static busybox, mounts, /dev/console and a shell for PID 1."
