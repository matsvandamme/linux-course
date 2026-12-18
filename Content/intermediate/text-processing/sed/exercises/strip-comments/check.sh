set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/sed
orig=/var/lib/linuxcourse/text-processing/sed-sshd.conf
out=$ws/clean.conf

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create sshd.conf."
[ -f "$out" ] || fail "There's no clean.conf in ~/lessons/sed yet."

want=$(mktemp)
trap 'rm -f "$want"' EXIT
awk '!/^[ \t]*#/ && !/^[ \t]*$/' "$orig" > "$want"

if cmp -s "$out" "$want"; then
    cmp -s "$ws/sshd.conf" "$orig" || pass "clean.conf is right. Note that sshd.conf changed too; sed only needs to read it here."
    pass "clean.conf holds just the $(wc -l < "$want") settings, and sshd.conf is untouched."
fi
[ -s "$out" ] || fail "clean.conf is empty. Run your sed command without the redirection and look at what it prints."
grep -q '^[[:space:]]*#' "$out" && fail "clean.conf still has comment lines. Some are indented with spaces or a tab."
grep -q '^[[:space:]]*$' "$out" && fail "clean.conf still has blank lines. Some contain only spaces or a tab."
missing=$(grep -vxF -f "$out" "$want" 2>/dev/null | head -n 1)
[ -n "$missing" ] && fail "clean.conf is missing the setting \"$missing\". Delete only lines whose first non-blank character is #."
fail "clean.conf has the right kind of lines, but not exactly the settings of sshd.conf in their order. Let sed read sshd.conf and write clean.conf."
