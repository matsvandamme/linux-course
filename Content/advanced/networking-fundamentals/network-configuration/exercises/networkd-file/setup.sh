set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace network-configuration

ws=$LEARNER_HOME/lessons/network-configuration
dir=/var/lib/linuxcourse/networking-fundamentals
record=$dir/network-configuration-request

# Keep the current request (setup must be idempotent); draw a new one otherwise.
if [ -f "$record" ] && [ -f "$ws/request.txt" ] && cmp -s "$record" "$ws/request.txt"; then
    exit 0
fi
install -d -m 700 "$dir"
net="10.$(( RANDOM % 256 )).$(( RANDOM % 256 ))"
{
    printf 'Interface:  enp%ds0\n' $(( 1 + RANDOM % 9 ))
    printf 'Address:    %s.%d/24\n' "$net" $(( 10 + RANDOM % 190 ))
    printf 'Gateway:    %s.1\n' "$net"
    printf 'DNS server: %s.53\n' "$net"
} > "$record.new"
mv "$record.new" "$record"
chmod 600 "$record"
cp "$record" "$ws/request.txt"
chown learner:learner "$ws/request.txt"
chmod 644 "$ws/request.txt"
