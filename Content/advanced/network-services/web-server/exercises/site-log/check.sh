set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
log=/var/log/nginx/ns-site.access.log
probe="ns-probe-$RANDOM$RANDOM"

for _ in 1 2 3 4 5; do
    status=$(curl -s -o /dev/null --max-time 5 -w '%{http_code}' "http://127.0.0.1:8180/?check=$probe" 2>/dev/null)
    sleep 0.3
    [ -f "$log" ] && grep -F -- "$probe" "$log" >/dev/null && \
        pass "Requests to port 8180 now land in ns-site.access.log. Follow it live with sudo tail -f $log."
    [ "$status" = 000 ] && break
done

if [ "$status" = 000 ]; then
    pgrep -x nginx >/dev/null || fail "nginx isn't running. Test the configuration with sudo nginx -t, then start it with sudo nginx."
    fail "Nothing answers on port 8180. Finish the first exercise, then reload nginx."
fi
[ -f "$log" ] || fail "There's no $log yet. Add an access_log directive to the port 8180 server block, test with sudo nginx -t and reload."
fail "$log exists, but requests to port 8180 aren't written to it. Is access_log inside the port 8180 server block, and did you reload?"
