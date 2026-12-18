set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/comparing-files
p=$ws/motd.patch

[ -f "$ws/motd.orig" ] && [ -f "$ws/motd" ] || fail "motd.orig or motd is missing. Use Reset Lesson to bring them back."
[ -f "$p" ] || fail "There's no motd.patch in ~/lessons/comparing-files yet."
[ -s "$p" ] || fail "motd.patch is empty. Did diff compare two identical files? Compare motd.orig with motd."
grep -q '^@@ ' "$p" || fail "motd.patch isn't in the unified format: there are no @@ lines. Add -u to diff."
from=$(awk '/^--- / { print $2; exit }' "$p")
to=$(awk '/^\+\+\+ / { print $2; exit }' "$p")
if [ "$(basename "$from")" = motd ] && [ "$(basename "$to")" = motd.orig ]; then
    fail "The patch goes the wrong way, from motd to motd.orig. Give diff the old file first: diff -u motd.orig motd."
fi

# Apply it to a copy of the original and compare with the edited file.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp "$ws/motd.orig" "$tmp/motd"
if timeout 5 patch -s -f -o "$tmp/result" "$tmp/motd" "$p" </dev/null >/dev/null 2>&1 && cmp -s "$tmp/result" "$ws/motd"; then
    pass "motd.patch turns motd.orig into motd. You could now mail those few lines instead of the whole file."
fi
fail "motd.patch doesn't turn motd.orig into motd. Recreate it with diff -u motd.orig motd > motd.patch, without editing either file."
