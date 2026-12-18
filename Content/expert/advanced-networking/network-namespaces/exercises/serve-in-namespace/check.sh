set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/serve-in-namespace.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
for ns in "$SERVER" "$CLIENT"; do
    [ -e "/run/netns/$ns" ] || fail "The namespace $ns is gone. Use Reset Lesson to recreate it."
done

listening=$(ip netns exec "$SERVER" ss -Hltn 2>/dev/null | awk '$4 ~ /:8080$/ {print "yes"}')
if [ -z "$listening" ]; then
    if ss -Hltn 2>/dev/null | awk '$4 ~ /:8080$/ {f=1} END {exit !f}'; then
        fail "Something listens on port 8080, but in the container's own namespace. Start the server inside $SERVER with ip netns exec."
    fi
    fail "Nothing listens on port 8080 inside $SERVER yet."
fi
got=$(ip netns exec "$CLIENT" curl -s -m 8 "http://$NET.1:8080/" 2>/dev/null)
case $got in
    *"$TOKEN"*) ;;
    *) fail "Port 8080 is open in $SERVER, but fetching http://$NET.1:8080/ from $CLIENT doesn't return the page from the site folder. Did you serve the right folder?" ;;
esac
if curl -s -m 3 http://127.0.0.1:8080/ >/dev/null 2>&1; then
    fail "The container itself answers on 127.0.0.1:8080, so the server isn't confined to $SERVER."
fi
pass "$CLIENT fetched the page over the veth, yet 127.0.0.1:8080 in the container stays closed: the socket exists only in $SERVER."
