set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace network-namespaces
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/serve-in-namespace.env
if [ ! -s "$env" ]; then
    words=(otter heron lynx badger falcon marten)
    i=$(( RANDOM % 6 ))
    j=$(( (i + 1 + RANDOM % 5) % 6 ))
    printf 'SERVER=an-sv-%s-%d\nCLIENT=an-sv-%s-%d\nNET=10.%d.%d\nTOKEN=%s\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$j]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 30 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" "tok-$(( 100000 + RANDOM * 7 % 900000 ))" > "$env"
fi
. "$env"
[ -e "/run/netns/$SERVER" ] || ip netns add "$SERVER"
[ -e "/run/netns/$CLIENT" ] || ip netns add "$CLIENT"
if ! ip -n "$SERVER" link show an-svs >/dev/null 2>&1; then
    ip link add an-svs netns "$SERVER" type veth peer name an-svc netns "$CLIENT"
    ip -n "$SERVER" addr add "$NET.1/24" dev an-svs
    ip -n "$CLIENT" addr add "$NET.2/24" dev an-svc
    ip -n "$SERVER" link set an-svs up
    ip -n "$CLIENT" link set an-svc up
fi
site=$WORKSPACE/site
install -d -o "$LEARNER" -g "$LEARNER" "$site"
printf '<h1>Hello from a namespace</h1>\n<p>%s</p>\n' "$TOKEN" > "$site/index.html"
chown "$LEARNER:$LEARNER" "$site/index.html"
cat > "$WORKSPACE/serve-in-namespace.txt" <<PLAN
Serve the folder $site on port 8080 from inside the server namespace.

server namespace:  $SERVER   address $NET.1
client namespace:  $CLIENT   address $NET.2
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/serve-in-namespace.txt"
