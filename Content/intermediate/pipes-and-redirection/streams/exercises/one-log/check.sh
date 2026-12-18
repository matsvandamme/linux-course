set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/streams
log=$ws/all.log
out_lines='copied notes.txt
copied budget.ods
copied todo.md
summary: 3 copied, 2 failed'
err_lines='sync.sh: cannot read photo.jpg: Permission denied
sync.sh: cannot read secrets.kdbx: Permission denied'
expected='copied notes.txt
sync.sh: cannot read photo.jpg: Permission denied
copied budget.ods
sync.sh: cannot read secrets.kdbx: Permission denied
copied todo.md
summary: 3 copied, 2 failed'

[ -e "$log" ] || fail "There's no all.log in ~/lessons/streams yet."
[ -f "$log" ] || fail "all.log exists but isn't a regular file."
content=$(cat "$log")
[ "$content" = "$expected" ] && pass "All six lines, in the order sync.sh wrote them: both descriptors shared one open file."
[ -n "$content" ] || fail "all.log is empty. Run ./sync.sh again with both streams redirected into it."
[ "$content" = "$out_lines" ] && fail "all.log has the normal output but no errors, so they went to the screen. Remember that 2>&1 copies whatever fd 1 points to at that moment."
[ "$content" = "$err_lines" ] && fail "all.log has the errors but not the normal output. Redirect standard output too."
if [ "$(grep -c '^summary:' "$log")" -gt 1 ]; then
    fail "all.log holds more than one run. Use > rather than >> so each run starts with an empty file."
fi
# Any line that sync.sh never printed means two writers overwrote each other.
while IFS= read -r line; do
    if ! grep -xF -- "$line" <<< "$expected" >/dev/null; then
        fail "all.log is scrambled: the file was opened twice, and two independent write positions overwrote each other. Use > all.log 2>&1 or &> all.log."
    fi
done < "$log"
fail "all.log doesn't hold sync.sh's six lines in order. Run it again with > all.log 2>&1."
