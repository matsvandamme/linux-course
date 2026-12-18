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
probe="ns-check-$RANDOM$RANDOM"

for _ in 1 2 3 4 5; do
    fetch "http://127.0.0.1:8280/$probe"
    if [ "$status" = 200 ] && grep 'backend on port 9280 received' <<<"$body" >/dev/null; then
        grep -x "  path: /$probe" <<<"$body" >/dev/null && \
            pass "Port 8280 forwards to the backend. The client only ever talks to nginx; nginx opens its own connection to 127.0.0.1:9280."
        seen=$(awk '/path:/ { print $2; exit }' <<<"$body")
        fail "Port 8280 reaches the backend, but a request for /$probe arrived as $seen. For this exercise, pass the URI on unchanged: no path after the address in proxy_pass."
    fi
    sleep 0.4
done
explain
fail "Port 8280 answers (HTTP $status), but not with the backend's reply. Does location / contain proxy_pass http://127.0.0.1:9280; ?"
