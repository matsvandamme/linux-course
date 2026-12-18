set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace analysis
ws=$LEARNER_HOME/lessons/analysis
log=$ws/access.log

# Keep an existing log (setup must be idempotent); generate a new one otherwise.
[ -s "$log" ] && exit 0

# The access log lives on the peer, readable only by root and adm there. The learner account on
# the peer has the password "learner" and sudo, so setup logs in over SSH like an admin would.
priv=/var/lib/linuxcourse/logs-analysis
install -d -m 700 "$priv"
printf '#!/bin/sh\necho learner\n' > "$priv/askpass"
chmod 700 "$priv/askpass"
peer_ssh() {
    SSH_ASKPASS="$priv/askpass" SSH_ASKPASS_REQUIRE=force DISPLAY=none \
        ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
            -o ConnectTimeout=5 -o PubkeyAuthentication=no learner@peer "$@"
}

# The peer may still be starting: wait for its web server and its SSH server.
for _ in $(seq 40); do
    curl -s -o /dev/null --max-time 2 http://peer/status && peer_ssh true </dev/null 2>/dev/null && break
    sleep 0.5
done
offset=$(peer_ssh 'sudo stat -c %s /var/log/nginx/access.log' </dev/null)

# One request: method, host, path, user agent (empty: curl's own) and referer.
fire() {
    local args=(-s -o /dev/null --max-time 5)
    case $1 in
        HEAD) args+=(-I) ;;
        POST) args+=(-d 'q=1') ;;
    esac
    [ -n "$4" ] && args+=(-A "$4")
    [ -n "$5" ] && args+=(-e "$5")
    curl "${args[@]}" "http://$2$3" || true
}

# Three clients: this container ("peer" by name), and the peer itself through 127.0.0.1 and
# through its own network address ("self"), so the log shows three different client addresses.
clients=(peer 127.0.0.1 self)
agents=(
    'Mozilla/5.0 (X11; Ubuntu; Linux x86_64; rv:133.0) Gecko/20100101 Firefox/133.0'
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Safari/605.1.15'
    'Wget/1.21.4'
    ''
)
requests=()
add() { # method path count [agent]
    local i agent client ref
    for ((i = 0; i < $3; i++)); do
        client=${clients[RANDOM % 3]}
        agent=${4-${agents[RANDOM % 4]}}
        ref=''
        [ $((RANDOM % 3)) -eq 0 ] && ref='http://www.course.test/'
        requests+=("$client|$1|$2|$agent|$ref")
    done
}

# Ordinary visitors: the counts are shuffled over the pages, so the busiest pages differ per setup.
pages=(/ /index.html /robots.txt /status /old-page)
mapfile -t counts < <(printf '%s\n' 30 22 15 7 4 | shuf)
for i in "${!pages[@]}"; do add GET "${pages[$i]}" "${counts[$i]}"; done
add HEAD / 3
add GET /favicon.ico 6
add GET /secret 3
add POST /index.html 2

# A scanner: one client, chosen at random, probes for well-known weak spots.
scanner=${clients[RANDOM % 3]}
for path in /wp-login.php /.env /admin /phpmyadmin/ /.git/config /backup.zip /cgi-bin/test.cgi /xmlrpc.php /server-status /config.php; do
    for _ in 1 2; do requests+=("$scanner|GET|$path|Mozilla/5.0 zgrab/0.x|"); done
done

# Send them in random order: the peer's share through SSH, this container's share directly,
# both at the same time.
mapfile -t requests < <(printf '%s\n' "${requests[@]}" | shuf)
remote=$(printf '%s\n' "${requests[@]}" | awk -F'|' '$1 != "peer"')
local_share=$(printf '%s\n' "${requests[@]}" | awk -F'|' '$1 == "peer"')
printf '%s\n' "$remote" | peer_ssh "$(declare -f fire)"'
    self=$(hostname -i | awk "{print \$1}")
    while IFS="|" read -r client method path agent ref; do
        [ -n "$client" ] || continue
        [ "$client" = self ] && client=$self
        fire "$method" "$client" "$path" "$agent" "$ref"
    done' &
while IFS='|' read -r client method path agent ref; do
    [ -n "$client" ] || continue
    fire "$method" "$client" "$path" "$agent" "$ref"
done <<<"$local_share"
wait

# Copy what was logged since setup began.
peer_ssh "sudo tail -c +$((offset + 1)) /var/log/nginx/access.log" </dev/null > "$log.tmp"
mv "$log.tmp" "$log"
chown learner:learner "$log"
chmod 644 "$log"
