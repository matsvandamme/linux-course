set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=/srv/acls/report.txt

[ -f "$f" ] || fail "/srv/acls/report.txt is missing. Use Reset Lesson to recreate it."
getent passwd bob >/dev/null || fail "The account bob is missing. Use Reset Lesson to bring him back."
[ "$(stat -c %U:%G "$f")" = learner:learner ] || fail "report.txt now belongs to $(stat -c %U:%G "$f"). Keep it learner:learner and use an ACL instead."
other=$(stat -c %a "$f"); other=${other: -1}
[ "$other" = 0 ] || fail "Everyone can now get at report.txt: the \"other\" permissions aren't --- any more. Put them back with chmod o= and give only bob access."
runuser -u bob -- test -w "$f" && fail "bob can write to report.txt. He should only be able to read it."
if runuser -u bob -- cat "$f" >/dev/null 2>&1; then
    getfacl -cp "$f" 2>/dev/null | grep '^user:bob:' >/dev/null \
        && pass "bob can read report.txt through his own ACL entry, and ls -l now shows a + after the mode."
    fail "bob can read report.txt, but not through a user:bob ACL entry. Give him his own entry with setfacl -m."
fi
if getfacl -cp "$f" 2>/dev/null | grep '^user:bob:r' >/dev/null; then
    fail "bob has an ACL entry with r, but still can't read the file. Look for #effective in getfacl's output: the mask may be limiting him."
fi
fail "bob can't read report.txt yet."
