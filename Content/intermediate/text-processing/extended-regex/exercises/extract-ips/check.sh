set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/extended-regex
orig=/var/lib/linuxcourse/text-processing/extended-regex-connections.log
out=$ws/ips.txt

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create connections.log."
[ -f "$out" ] || fail "There's no ips.txt in ~/lessons/extended-regex yet."

# Every run of four dot-separated numbers is an address (the log has no other dotted quads).
want=$(mktemp)
trap 'rm -f "$want"' EXIT
awk '{
    s = $0
    while (match(s, /[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/)) {
        print substr(s, RSTART, RLENGTH)
        s = substr(s, RSTART + RLENGTH)
    }
}' "$orig" > "$want"

cmp -s "$out" "$want" && pass "All $(wc -l < "$want") addresses, in order, one per line. grep -o prints every match, not just every matching line."
[ -s "$out" ] || fail "ips.txt is empty. Try your pattern with grep -oE on connections.log first."

whole=$(grep -c ' ' "$out")
[ "$whole" -gt 0 ] && fail "ips.txt contains whole log lines. Print only the matching part of each line."
extra=$(grep -vxF -f "$want" "$out" 2>/dev/null | head -n 1)
missing=$(grep -vxF -f "$out" "$want" 2>/dev/null | head -n 1)
[ -n "$extra" ] && fail "ips.txt includes \"$extra\", which isn't an IPv4 address from the log. An address has exactly four numbers."
[ -n "$missing" ] && fail "ips.txt is missing $missing. Remember that one line can hold two addresses."
fail "ips.txt has the right addresses, but not each occurrence in the order of the log. Don't sort or deduplicate."
