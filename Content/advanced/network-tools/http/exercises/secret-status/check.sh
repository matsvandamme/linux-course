set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/http/secret-status.txt

[ -f "$file" ] || fail "There's no secret-status.txt in ~/lessons/http yet."
answer=$(tr -d '[:space:]' < "$file")
[ -n "$answer" ] || fail "secret-status.txt is empty."
[ "$answer" = 403 ] && pass "403 Forbidden: the server understood the request and refuses it. A 4xx code always means the client side has to change something."
if grep -qi '<html' "$file"; then
    fail "secret-status.txt holds the response body. Discard the body with -o /dev/null and print only the code with -w."
fi
case $answer in
    *HTTP/*) fail "The file holds a status line or headers. Keep only the three-digit code: -w '%{http_code}' prints exactly that." ;;
    000) fail "000 means curl got no HTTP response at all. Check the URL: http://peer/secret." ;;
    [1-5][0-9][0-9]) fail "$answer isn't the code that /secret returns. Check the URL, and don't follow redirects." ;;
esac
fail "secret-status.txt should contain only the three-digit status code."
