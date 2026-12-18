set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/http/headers.txt

[ -f "$file" ] || fail "There's no headers.txt in ~/lessons/http yet."
[ -s "$file" ] || fail "headers.txt is empty. Did curl print anything? Try the command without the redirection first."
status=$(head -n 1 "$file" | tr -d '\r')
if grep -qi '<html' "$file" && ! grep -q '^HTTP/' "$file"; then
    fail "headers.txt holds an HTML page, the response body. Ask curl for the headers only."
fi
case $status in
    "HTTP/"*" 301"*) ;;
    "HTTP/"*" 200"*) fail "headers.txt starts with \"$status\": that's the page the redirect leads to. Ask for /old-page itself, without following redirects." ;;
    "HTTP/"*) fail "headers.txt starts with \"$status\". Check the URL: it should be http://peer/old-page." ;;
    *) fail "The first line of headers.txt should be the status line, starting with HTTP/. Save only what curl -I prints." ;;
esac
location=$(tr -d '\r' < "$file" | awk 'tolower($1) == "location:" { print $2; exit }')
[ -n "$location" ] || fail "The status line says 301, but there's no Location header in the file."
grep -qi '<html' "$file" && pass "The headers are there (status 301, Location: $location), plus the body. curl -I alone would have saved only the headers."
pass "301 Moved Permanently, and the Location header points to $location: everything a client needs to follow the redirect."
