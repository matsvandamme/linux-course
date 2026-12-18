set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ip-addressing

ws=$LEARNER_HOME/lessons/ip-addressing
dir=/var/lib/linuxcourse/networking-fundamentals
record=$dir/ip-addressing-cidr

# Keep the current network (setup must be idempotent); draw a new one otherwise.
if [ -f "$record" ] && [ -f "$ws/cidr.txt" ] && [ "$(cat "$ws/cidr.txt")" = "$(cat "$record")" ]; then
    exit 0
fi

case $(( RANDOM % 3 )) in
    0) a=10;  b=$(( RANDOM % 256 )) ;;
    1) a=172; b=$(( 16 + RANDOM % 16 )) ;;
    2) a=192; b=168 ;;
esac
c=$(( RANDOM % 256 ))
d=$(( 1 + RANDOM % 254 ))
prefix=$(( 18 + RANDOM % 11 ))   # /18 to /28, so the split moves between the 3rd and 4th octets
cidr="$a.$b.$c.$d/$prefix"

install -d -m 700 "$dir"
printf '%s\n' "$cidr" > "$record"
chmod 600 "$record"
printf '%s\n' "$cidr" > "$ws/cidr.txt"
chown learner:learner "$ws/cidr.txt"
rm -f "$ws/network.txt" "$ws/hosts.txt"
