set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/http/page.html
# The peer runs the same image, so its index page is this file.
expected=/etc/linuxcourse/peer/www/index.html

[ -f "$file" ] || fail "There's no page.html in ~/lessons/http yet."
cmp -s "$file" "$expected" && pass "page.html is the real index page: curl followed the 301 to /index.html and saved what it found there."
grep -q '301 Moved Permanently' "$file" && fail "page.html is nginx's little \"301 Moved Permanently\" page: curl saved the redirect itself. Tell it to follow redirects."
grep -q '^HTTP/' "$file" && fail "page.html starts with response headers. Save only the body (no -i or -D into the same file)."
[ -s "$file" ] || fail "page.html is empty."
fail "page.html isn't the peer's index page. Download http://peer/old-page and follow the redirect."
