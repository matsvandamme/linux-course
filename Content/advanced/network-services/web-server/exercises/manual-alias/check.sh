set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
src=$LEARNER_HOME/lessons/web-server/manual/guide.html

[ -f "$src" ] || fail "The manual in ~/lessons/web-server/manual is missing. Use Reset Lesson to bring it back."
want=$(awk 'match($0, /guide-[0-9a-f]+/) { print substr($0, RSTART, RLENGTH); exit }' "$src")

fetch() {
    local resp
    resp=$(curl -s --max-time 5 -w '\n%{http_code}' "$1" 2>/dev/null)
    status=${resp##*$'\n'}
    body=${resp%$'\n'*}
}

for _ in 1 2 3 4 5; do
    fetch http://127.0.0.1:8180/manual/guide.html
    if [ "$status" = 200 ] && [ -n "$want" ] && grep -F -- "$want" <<<"$body" >/dev/null; then
        fetch http://127.0.0.1:8180/manual/
        [ "$status" = 200 ] && grep 'Lab manual' <<<"$body" >/dev/null && \
            pass "/manual/ is served from the manual's own directory. With alias, nginx swaps the /manual/ prefix for the path you gave."
        index_status=$status
    fi
    sleep 0.4
done

if [ -n "${index_status:-}" ]; then
    fail "/manual/guide.html works, but /manual/ itself answers $index_status. Is index.html in the manual's directory, and does the alias path end with a slash?"
fi
case $status in
    000)
        pgrep -x nginx >/dev/null || fail "nginx isn't running. Test the configuration with sudo nginx -t, then start it with sudo nginx."
        fail "Nothing answers on port 8180. Finish the previous exercise first, then reload nginx." ;;
    404) fail "http://localhost:8180/manual/guide.html answers 404. With root, nginx appends the whole URI, /manual/guide.html, to the path; alias replaces the /manual/ part instead." ;;
    403) fail "http://localhost:8180/manual/guide.html answers 403 Forbidden. The www-data workers must be able to read the files: serve a copy from /var/www/ns-manual." ;;
    200) fail "http://localhost:8180/manual/guide.html answers, but not with the guide from ~/lessons/web-server/manual. Copy the manual again." ;;
    *) fail "http://localhost:8180/manual/guide.html answered with HTTP status $status. Look in /var/log/nginx/error.log for the reason." ;;
esac
