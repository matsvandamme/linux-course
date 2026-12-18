set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sockets

dir=/var/lib/linuxcourse/networking-fundamentals
record=$dir/sockets-udp-port

listening() { [ -n "$(ss -Hlun "sport = :$1")" ]; }

# Keep a running listener (setup must be idempotent); start a new one otherwise.
if [ -f "$record" ] && listening "$(cat "$record")"; then
    exit 0
fi
pkill -x socat || true

port=$(( 30000 + RANDOM % 10000 ))
while listening "$port"; do port=$(( 30000 + RANDOM % 10000 )); done

# A root-owned UDP service: it receives datagrams on all addresses and discards them.
setsid socat -u "UDP4-RECV:$port,reuseaddr" OPEN:/dev/null,wronly < /dev/null > /dev/null 2>&1 &
for _ in 1 2 3 4 5 6 7 8 9 10; do
    listening "$port" && break
    sleep 0.2
done
listening "$port"

install -d -m 700 "$dir"
printf '%s\n' "$port" > "$record"
chmod 600 "$record"
rm -f "$LEARNER_HOME/lessons/sockets/udp-port"
