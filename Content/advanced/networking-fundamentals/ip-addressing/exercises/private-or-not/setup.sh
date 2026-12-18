set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ip-addressing

ws=$LEARNER_HOME/lessons/ip-addressing
dir=/var/lib/linuxcourse/networking-fundamentals
record=$dir/ip-addressing-addresses

# Keep the current list (setup must be idempotent); draw a new one otherwise.
if [ -f "$record" ] && [ -f "$ws/addresses.txt" ] && cmp -s "$record" "$ws/addresses.txt"; then
    exit 0
fi

r() { echo $(( RANDOM % 256 )); }
h() { echo $(( 1 + RANDOM % 254 )); }
private() {
    case $(( RANDOM % 3 )) in
        0) echo "10.$(r).$(r).$(h)" ;;
        1) echo "172.$(( 16 + RANDOM % 16 )).$(r).$(h)" ;;
        2) echo "192.168.$(r).$(h)" ;;
    esac
}
lookalike() {
    case $1 in
        0) echo "172.$(( 1 + RANDOM % 15 )).$(r).$(h)" ;;      # just below 172.16/12
        1) echo "172.$(( 32 + RANDOM % 32 )).$(r).$(h)" ;;     # just above it
        2) echo "100.$(( 64 + RANDOM % 64 )).$(r).$(h)" ;;     # CGNAT, RFC 6598
        3) echo "169.254.$(( 1 + RANDOM % 254 )).$(h)" ;;      # link-local
        4) echo "192.169.$(r).$(h)" ;;                         # next to 192.168/16
        5) echo "127.$(r).$(r).$(h)" ;;                        # loopback
        6) echo "11.$(r).$(r).$(h)" ;;                         # next to 10/8
    esac
}

list=$(
    for _ in 1 2 3 4; do private; done
    for kind in $(shuf -i 0-6 -n 4); do lookalike "$kind"; done
)
install -d -m 700 "$dir"
printf '%s\n' "$list" | sort -u | shuf > "$record"
chmod 600 "$record"
cp "$record" "$ws/addresses.txt"
chown learner:learner "$ws/addresses.txt"
chmod 644 "$ws/addresses.txt"
rm -f "$ws/private.txt"
