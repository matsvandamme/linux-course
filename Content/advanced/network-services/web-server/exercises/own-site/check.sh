set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
src=$LEARNER_HOME/lessons/web-server/site/index.html

[ -f "$src" ] || fail "The site in ~/lessons/web-server/site is missing. Use Reset Lesson to bring it back."
want=$(awk 'match($0, /site-[0-9a-f]+/) { print substr($0, RSTART, RLENGTH); exit }' "$src")

# Fetch a URL; sets $status (000 when nothing answered) and $body.
fetch() {
    local resp
    resp=$(curl -s --max-time 5 -w '\n%{http_code}' "$1" 2>/dev/null)
    status=${resp##*$'\n'}
    body=${resp%$'\n'*}
}

# A reload hands requests to new workers gracefully, so give a fresh reload a moment.
for _ in 1 2 3 4 5; do
    fetch http://127.0.0.1:8180/
    [ "$status" = 200 ] && [ -n "$want" ] && grep -F -- "$want" <<<"$body" >/dev/null && \
        pass "Port 8180 serves your site. The master process read the new server block; its workers answered the request."
    sleep 0.4
done

case $status in
    000)
        pgrep -x nginx >/dev/null || fail "nginx isn't running. Test the configuration with sudo nginx -t, then start it with sudo nginx."
        fail "nginx is running, but nothing answers on port 8180. Is your server block linked into /etc/nginx/sites-enabled, and did you reload with sudo nginx -s reload?" ;;
    403) fail "Port 8180 answers 403 Forbidden. The workers run as www-data: can they read the document root? Serve a copy from /var/www/ns-site, not your home directory." ;;
    404) fail "Port 8180 answers 404 Not Found for /. nginx looks for index.html inside the directory named by root: check root and the copied files." ;;
    200) fail "Port 8180 answers, but not with the page from ~/lessons/web-server/site/index.html. Copy the site to /var/www/ns-site again and check root." ;;
    *) fail "Port 8180 answered with HTTP status $status. Look in /var/log/nginx/error.log for the reason." ;;
esac
