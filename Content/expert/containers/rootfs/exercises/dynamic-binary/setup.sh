set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace rootfs
rec=/var/lib/linuxcourse/containers
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/rootfs-calc" ]; then
    printf 'a=%s\nb=%s\nc=%s\n' "$(( 11 + RANDOM % 80 ))" "$(( 11 + RANDOM % 80 ))" "$(( 100 + RANDOM % 900 ))" > "$rec/rootfs-calc"
    chmod 600 "$rec/rootfs-calc"
fi
install -o learner -g learner -m 644 "$rec/rootfs-calc" "$WORKSPACE/calc.txt"
# A ready busybox rootfs that has no jq yet.
r=$WORKSPACE/dyn-rootfs
if [ ! -x "$r/bin/busybox" ]; then
    rm -rf "$r"
    mkdir -p "$r"/{bin,etc,proc,sys,dev,tmp,root}
    cp /usr/bin/busybox "$r/bin/busybox"
    chroot "$r" /bin/busybox --install -s /bin
    printf 'root:x:0:0:root:/root:/bin/sh\n' > "$r/etc/passwd"
fi
