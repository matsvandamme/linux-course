set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/dns/mx

want=$(dig +short +time=3 +tries=2 @peer course.test MX 2>/dev/null | awk '!d && NF == 2 { sub(/\.$/, "", $2); print tolower($2); d = 1 }')
[ -n "$want" ] || fail "The peer's DNS server isn't answering right now. Use Reset Lesson to restart the lab."

[ -f "$answer" ] || fail "There's no mx file in ~/lessons/dns yet."
got=$(awk '!d && NF { print tolower($0); d = 1 }' "$answer" | tr -d '\r')
[ -n "$got" ] || fail "mx is empty. Write the host name from the MX record into it."
set -- $got
if [ $# -gt 1 ]; then
    fail "mx holds \"$got\". The number is the preference; write only the host name that follows it."
fi
got=${got%.}
[ "$got" = "$want" ] && pass "Right: mail for course.test goes to $want, which is itself a CNAME for www.course.test."
[ "$got" = "www.course.test" ] && fail "www.course.test is where the CNAME leads. The question asks for the name in the MX record itself."
[ "$got" = "course.test" ] && fail "course.test is the domain you asked about. The MX record's data names a different host."
fail "mx says \"$got\", which isn't the MX target. Ask the peer: dig @peer course.test MX."
