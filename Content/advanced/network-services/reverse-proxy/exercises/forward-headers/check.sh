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

for _ in 1 2 3 4 5; do
    fetch -H 'Host: shop.lab.test' http://127.0.0.1:8280/
    if [ "$status" = 200 ] && grep 'backend on port 9280 received' <<<"$body" >/dev/null; then
        host=$(awk '/^  Host:/ { print $2; exit }' <<<"$body")
        xff=$(awk -F': ' '/^  X-Forwarded-For:/ { print $2; exit }' <<<"$body")
        if [ "$host" = shop.lab.test ] && grep -E '(^|[ ,])127\.0\.0\.1($|[ ,])' <<<"$xff" >/dev/null; then
            pass "The backend now sees Host: shop.lab.test and X-Forwarded-For: $xff, so it knows which site was asked for and by whom."
        fi
        last_host=$host last_xff=$xff
    fi
    sleep 0.4
done
if [ -n "${last_host:-}" ]; then
    [ "$last_host" = shop.lab.test ] || fail "A request for shop.lab.test reached the backend with Host: $last_host. Pass the client's Host header on with proxy_set_header Host \$host;"
    fail "Host is right, but X-Forwarded-For is $last_xff. Add proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;"
fi
explain
fail "Port 8280 answers (HTTP $status), but not with the backend's reply. Finish the previous exercise first."
