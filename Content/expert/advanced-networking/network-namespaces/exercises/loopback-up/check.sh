set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/loopback-up.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
[ -e "/run/netns/$NS" ] || fail "The namespace $NS is gone. Use Reset Lesson to recreate it."
file=$LEARNER_HOME/lessons/network-namespaces/token.txt
state=$(ip -n "$NS" -br link show lo 2>/dev/null | awk '{print $2}')
if [ "$state" != UNKNOWN ] && [ "$state" != UP ]; then
    [ -s "$file" ] && fail "token.txt exists, but lo in $NS is still $state. Fetch the page from a working loopback, from inside the namespace."
    fail "The loopback interface in $NS is $state, so nothing can connect to 127.0.0.1 there yet."
fi
[ -s "$file" ] || fail "lo is up in $NS. Now fetch http://127.0.0.1:$PORT/ from inside it and save the answer in ~/lessons/network-namespaces/token.txt."
if [ "$(tr -d '[:space:]' < "$file")" = "$TOKEN" ]; then
    pass "lo is up in $NS and token.txt holds the page. A new namespace starts with loopback switched off."
fi
fail "token.txt doesn't contain the page that http://127.0.0.1:$PORT/ returns inside $NS."
