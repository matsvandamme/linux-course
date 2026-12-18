set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace network-namespaces
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/loopback-up.env
if [ ! -s "$env" ]; then
    words=(cedar birch alder maple willow rowan)
    printf 'NS=an-lo-%s-%d\nPORT=%d\nTOKEN=%s\n' "${words[$(( RANDOM % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 7100 + RANDOM % 900 ))" "key-$(( 100000 + RANDOM * 7 % 900000 ))" > "$env"
fi
. "$env"
if [ ! -e "/run/netns/$NS" ]; then
    ip netns add "$NS"
    docroot=/tmp/an-lo-site-$NS
    install -d "$docroot"
    printf '%s\n' "$TOKEN" > "$docroot/index.html"
    # Listening on every address works even while lo is down; connecting to 127.0.0.1 does not.
    ip netns exec "$NS" setsid python3 -m http.server "$PORT" --directory "$docroot" </dev/null >/dev/null 2>&1 &
    sleep 1
fi
cat > "$WORKSPACE/loopback-up.txt" <<PLAN
Namespace: $NS
Port: $PORT

A small web server listens on that port inside the namespace.
Fetch http://127.0.0.1:$PORT/ from inside the namespace and save what it returns
to ~/lessons/network-namespaces/token.txt.
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/loopback-up.txt"
rm -f "$WORKSPACE/token.txt"
