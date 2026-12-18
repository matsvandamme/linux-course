set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace troubleshooting
ws=$LEARNER_HOME/lessons/troubleshooting
record=/var/lib/linuxcourse/network-tools/troubleshooting-ticket

# Keep an existing ticket (setup must be idempotent); make a new one otherwise.
if [ -f "$ws/ticket.txt" ] && [ -f "$record" ]; then
    exit 0
fi
ports=(3000 5000 8080 8443 9090)
port=${ports[RANDOM % ${#ports[@]}]}
if (( RANDOM % 2 )); then
    # A live host with nothing listening on that port: the peer answers with a reset.
    host=$(getent hosts peer | awk '{ print $1; exit }')
    [ -n "$host" ] || host=peer
else
    # An address from TEST-NET-3 (RFC 5737), which no network routes: nothing ever answers.
    host=203.0.113.$(( RANDOM % 200 + 20 ))
fi
install -d -m 700 /var/lib/linuxcourse /var/lib/linuxcourse/network-tools
printf '%s %s\n' "$host" "$port" > "$record"
chmod 600 "$record"
cat > "$ws/ticket.txt" <<TICKET
Ticket #$(( RANDOM % 9000 + 1000 )): "The app server is down!"

Users can't connect to the service at $host, TCP port $port.
Find out how the connection fails. Is the host rejecting the connection,
or does nothing answer at all?

Write your diagnosis, the single word refused or timeout, into
~/lessons/troubleshooting/diagnosis.txt.
TICKET
chown "$LEARNER:$LEARNER" "$ws/ticket.txt"
