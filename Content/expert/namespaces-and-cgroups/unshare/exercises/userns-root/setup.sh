set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace unshare
rec=/var/lib/linuxcourse/namespaces-and-cgroups
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/unshare-user-sleep" ]; then
    echo $(( 7000 + RANDOM % 1000 )) > "$rec/unshare-user-sleep"
    chmod 600 "$rec/unshare-user-sleep"
fi
install -o learner -g learner -m 644 "$rec/unshare-user-sleep" "$WORKSPACE/user-sleep.txt"
