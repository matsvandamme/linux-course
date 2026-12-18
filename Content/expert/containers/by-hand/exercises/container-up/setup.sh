set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace by-hand
rec=/var/lib/linuxcourse/containers
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/by-hand-hostname" ]; then
    words=(otter heron lynx badger falcon marten ibis stoat)
    printf 'ct-%s-%s\n' "${words[$(( RANDOM % ${#words[@]} ))]}" "$(( 100 + RANDOM % 900 ))" > "$rec/by-hand-hostname"
    chmod 600 "$rec/by-hand-hostname"
fi
install -o learner -g learner -m 644 "$rec/by-hand-hostname" "$WORKSPACE/hostname.txt"
# The rootfs of the last lesson, plus a few device files (root-owned, like a real image).
r=$WORKSPACE/rootfs
if [ ! -x "$r/bin/busybox" ]; then
    rm -rf "$r"
    mkdir -p "$r"/{bin,etc,proc,sys,dev,tmp,root}
    cp /usr/bin/busybox "$r/bin/busybox"
    chroot "$r" /bin/busybox --install -s /bin
    printf "root:x:0:0:root:/root:/bin/sh\n" > "$r/etc/passwd"
    mknod -m 666 "$r/dev/null" c 1 3
    mknod -m 666 "$r/dev/zero" c 1 5
    mknod -m 666 "$r/dev/urandom" c 1 9
fi
