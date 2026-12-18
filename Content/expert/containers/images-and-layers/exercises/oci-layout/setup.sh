set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace images-and-layers
rec=/var/lib/linuxcourse/containers
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/images-token" ]; then
    printf 'ct-%s\n' "$(od -An -N6 -tx1 /dev/urandom | tr -d ' \n')" > "$rec/images-token"
    chmod 600 "$rec/images-token"
fi
install -o learner -g learner -m 644 "$rec/images-token" "$WORKSPACE/token.txt"
