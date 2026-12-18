set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace unshare
rec=/var/lib/linuxcourse/namespaces-and-cgroups
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/unshare-pid-sleep" ]; then
    echo $(( 5000 + RANDOM % 1000 )) > "$rec/unshare-pid-sleep"
    chmod 600 "$rec/unshare-pid-sleep"
fi
install -o learner -g learner -m 644 "$rec/unshare-pid-sleep" "$WORKSPACE/pid-sleep.txt"
