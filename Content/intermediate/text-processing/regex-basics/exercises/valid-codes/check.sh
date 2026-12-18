set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/regex-basics
orig=/var/lib/linuxcourse/text-processing/regex-basics-codes.txt
out=$ws/valid.txt

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create codes.txt."
[ -f "$out" ] || fail "There's no valid.txt in ~/lessons/regex-basics yet."

want=$(mktemp)
trap 'rm -f "$want"' EXIT
LC_ALL=C awk '/^[A-Z][A-Z]-[0-9][0-9][0-9][0-9]$/' "$orig" > "$want"

cmp -s "$out" "$want" && pass "All $(wc -l < "$want") valid codes and nothing else. Anchors at both ends made the difference."
[ -s "$out" ] || fail "valid.txt is empty. Try your pattern with grep on codes.txt first and look at what it prints."

extra=$(grep -vxF -f "$want" "$out" 2>/dev/null | head -n 1)
missing=$(grep -vxF -f "$out" "$want" 2>/dev/null | head -n 1)
if [ -n "$extra" ]; then
    fail "valid.txt includes \"$extra\", which isn't exactly two capitals, a dash and four digits. Anchor the pattern at both ends and count precisely."
fi
if [ -n "$missing" ]; then
    fail "valid.txt is missing \"$missing\". Your pattern is too strict somewhere."
fi
fail "valid.txt has the right codes, but not once each in the order of codes.txt. Write grep's output straight to the file."
