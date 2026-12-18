set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/regex-basics
orig=/var/lib/linuxcourse/text-processing/regex-basics-draft.txt
out=$ws/doubles.txt

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create draft.txt."
[ -f "$out" ] || fail "There's no doubles.txt in ~/lessons/regex-basics yet."

# A line counts when some whole word is followed by one space and the same whole word.
want=$(mktemp)
trap 'rm -f "$want"' EXIT
awk '{ for (i = 1; i < NF; i++) if ($i == $(i + 1)) { print; next } }' "$orig" > "$want"

cmp -s "$out" "$want" && pass "All $(wc -l < "$want") lines with a doubled word, and no look-alikes. The back-reference \\1 did the comparing."
[ -s "$out" ] || fail "doubles.txt is empty. Test your pattern with grep on draft.txt first."

extra=$(grep -vxF -f "$want" "$out" 2>/dev/null | head -n 1)
missing=$(grep -vxF -f "$out" "$want" 2>/dev/null | head -n 1)
if [ -n "$extra" ]; then
    fail "doubles.txt includes \"$extra\", which has no doubled whole word. Make the group start and end at word boundaries."
fi
if [ -n "$missing" ]; then
    fail "doubles.txt is missing \"$missing\". Your pattern is too strict somewhere."
fi
fail "doubles.txt has the right lines, but not once each in the order of draft.txt. Write grep's output straight to the file."
