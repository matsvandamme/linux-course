set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/structured-data
store=/var/lib/linuxcourse/text-processing
out=$ws/missing.txt

[ -s "$store/structured-expected.txt" ] || fail "The exercise isn't set up. Use Reset Lesson to create expected.txt and logins.txt."
[ -f "$out" ] || fail "There's no missing.txt in ~/lessons/structured-data yet."

want=$(mktemp)
trap 'rm -f "$want"' EXIT
awk 'NR == FNR { seen[$0] = 1; next } !($0 in seen)' "$store/structured-logins.txt" "$store/structured-expected.txt" \
    | LC_ALL=C sort -u > "$want"

cmp -s "$out" "$want" && pass "$(wc -l < "$want") users never logged in. comm's first column held exactly those names."
[ -s "$out" ] || fail "missing.txt is empty. Check that both comm inputs are sorted."
grep -qx -e quinn -e rosa "$out" && fail "missing.txt lists quinn or rosa, who logged in but aren't expected. You want lines only in expected.txt: comm's column 1."
extra=$(grep -vxF -f "$want" "$out" 2>/dev/null | head -n 1)
[ -n "$extra" ] && fail "missing.txt lists $extra, who did log in. Did you sort both files before comm?"
missing=$(grep -vxF -f "$out" "$want" 2>/dev/null | head -n 1)
[ -n "$missing" ] && fail "missing.txt doesn't list $missing, who never logged in."
fail "missing.txt has the right names, but not once each in sorted order."
