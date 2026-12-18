set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace rootfs
rec=/var/lib/linuxcourse/containers
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/rootfs-user" ]; then
    words=(otter heron lynx badger falcon marten ibis stoat)
    printf 'user=ct-%s\nuid=%s\n' "${words[$(( RANDOM % ${#words[@]} ))]}" "$(( 2000 + RANDOM % 1000 ))" > "$rec/rootfs-user"
    chmod 600 "$rec/rootfs-user"
fi
install -o learner -g learner -m 644 "$rec/rootfs-user" "$WORKSPACE/user.txt"
