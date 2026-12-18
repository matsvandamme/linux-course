set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace unshare
rec=/var/lib/linuxcourse/namespaces-and-cgroups
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/unshare-uts-hostname" ]; then
    words=(otter heron lynx badger falcon marten)
    printf 'nc-%s-%s\n' "${words[$(( RANDOM % ${#words[@]} ))]}" "$(( 100 + RANDOM % 900 ))" > "$rec/unshare-uts-hostname"
    chmod 600 "$rec/unshare-uts-hostname"
fi
install -o learner -g learner -m 644 "$rec/unshare-uts-hostname" "$WORKSPACE/uts-hostname.txt"
