set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
j=$LEARNER_HOME/lessons/tar/journal
a=$j/journal.tar

[ -f "$a" ] || fail "journal.tar is missing from ~/lessons/tar/journal. Use Reset Lesson to get it back."
members=$(tar -tf "$a" 2>/dev/null) || fail "tar can't read journal.tar any more. Use Reset Lesson to start again."

if ! grep -qx 'day1.txt' <<<"$members"; then
    fail "day1.txt has gone from journal.tar, and it only existed inside the archive. Creating with -c starts a new archive; use Reset Lesson and add to the existing one instead."
fi
count=$(grep -cx 'day3.txt' <<<"$members")
if [ "$count" -eq 0 ]; then
    other=$(grep -m1 '/day3\.txt$' <<<"$members")
    [ -n "$other" ] && fail "day3.txt is in the archive as $other. Run tar from inside ~/lessons/tar/journal so the member is called just day3.txt."
    fail "journal.tar still holds only day1.txt and day2.txt."
fi
[ "$count" -gt 1 ] && pass "day3.txt is in journal.tar, $count times in fact: each -r adds another copy, and extracting keeps the last one."
pass "journal.tar now holds day1.txt, day2.txt and day3.txt. -r wrote the new member after the old ones without rewriting them."
