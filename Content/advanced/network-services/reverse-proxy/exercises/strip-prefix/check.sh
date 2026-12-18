set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# Fetch through the learner's proxy; sets $status (000 when nothing answered) and $body.
fetch() {
    local resp
    resp=$(curl -s --max-time 5 -w '
%{http_code}' "$@" 2>/dev/null)
    status=${resp##*$'
'}
    body=${resp%$'
'*}
}

# Explains a failed fetch from port 8280 and exits.
explain() {
    case $status in
        000)
            pgrep -x nginx >/dev/null || fail "nginx isn't running. Test the configuration with sudo nginx -t, then start it with sudo nginx."
            fail "nginx is running, but nothing answers on port 8280. Is your server block linked into /etc/nginx/sites-enabled, and did you reload?" ;;
        502)
            curl -s -o /dev/null --max-time 2 http://127.0.0.1:9280/ || \
                fail "Port 8280 answers 502 Bad Gateway because the backend isn't running. Start it again with: setsid python3 ~/lessons/reverse-proxy/backend.py 9280 >/dev/null 2>&1 &"
            fail "Port 8280 answers 502 Bad Gateway: nginx couldn't reach the backend. Check the address and port in proxy_pass (the backend is 127.0.0.1:9280)." ;;
        504) fail "Port 8280 answers 504 Gateway Timeout: the backend didn't answer in time. Is proxy_pass pointing at 127.0.0.1:9280?" ;;
    esac
}
probe="ns-item-$RANDOM$RANDOM"

for _ in 1 2 3 4 5; do
    fetch "http://127.0.0.1:8280/api/items/$probe"
    if [ "$status" = 200 ] && grep 'backend on port 9280 received' <<<"$body" >/dev/null; then
        seen=$(awk '/path:/ { print $2; exit }' <<<"$body")
        [ "$seen" = "/items/$probe" ] && \
            pass "/api/items/$probe arrived at the backend as $seen: the URI in proxy_pass replaced the /api/ prefix."
    fi
    sleep 0.4
done
if [ -n "${seen:-}" ]; then
    case $seen in
        /api/*) fail "The backend still sees $seen. Give proxy_pass a URI: end the address with a slash, as in http://127.0.0.1:9280/" ;;
        //*) fail "The backend sees $seen, with a double slash. The location and the URI in proxy_pass should both end in a slash: location /api/ and http://127.0.0.1:9280/" ;;
    esac
    fail "A request for /api/items/$probe reached the backend as $seen, not /items/$probe."
fi
explain
fail "/api/items/... on port 8280 answers HTTP $status, not the backend's reply. Add a location /api/ block with its own proxy_pass."
