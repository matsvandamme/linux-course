set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sockets

ws=$LEARNER_HOME/lessons/sockets
dir=/var/lib/linuxcourse/networking-fundamentals
record=$dir/sockets-tcp-port

# Keep the current port (setup must be idempotent); draw a new one otherwise.
if [ -f "$record" ] && [ -f "$ws/tcp-port" ] && [ "$(cat "$ws/tcp-port")" = "$(cat "$record")" ]; then
    exit 0
fi
port=$(( 40000 + RANDOM % 10000 ))
while [ -n "$(ss -Hltn "sport = :$port")" ]; do port=$(( 40000 + RANDOM % 10000 )); done

install -d -m 700 "$dir"
printf '%s\n' "$port" > "$record"
chmod 600 "$record"
printf '%s\n' "$port" > "$ws/tcp-port"
chown learner:learner "$ws/tcp-port"
