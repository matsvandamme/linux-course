set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=/srv/acls/budget.csv

[ -f "$f" ] || fail "/srv/acls/budget.csv is missing. Use Reset Lesson to recreate it."
getent passwd alice >/dev/null || fail "The account alice is missing. Use Reset Lesson to bring her back."
other=$(stat -c %a "$f"); other=${other: -1}
[ "$other" = 0 ] || fail "Others can now get at budget.csv too. Put the other permissions back with chmod o=, and fix only the mask."
runuser -u bob -- test -w "$f" && fail "bob can write to budget.csv now too. Only alice should be able to."
if runuser -u alice -- test -w "$f"; then
    getfacl -cp "$f" 2>/dev/null | grep '^user:alice:rw' >/dev/null \
        || fail "alice can write, but her own ACL entry has changed. Keep user:alice:rw- and raise the mask instead."
    pass "alice can write to budget.csv: the mask no longer cuts her rw- entry down to r--."
fi
fail "alice still can't write to budget.csv. getfacl shows her entry as rw-, but look at its #effective rights."
