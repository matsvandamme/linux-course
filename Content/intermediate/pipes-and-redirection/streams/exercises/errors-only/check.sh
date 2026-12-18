set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/streams
log=$ws/errors.log
expected='sync.sh: cannot read photo.jpg: Permission denied
sync.sh: cannot read secrets.kdbx: Permission denied'

[ -e "$log" ] || fail "There's no errors.log in ~/lessons/streams yet."
[ -f "$log" ] || fail "errors.log exists but isn't a regular file."
[ -s "$log" ] || fail "errors.log is empty. Did the errors still appear on your screen? Then you redirected file descriptor 1, not 2."
content=$(cat "$log")
[ "$content" = "$expected" ] && pass "errors.log holds exactly the two error lines: you redirected file descriptor 2 and nothing else."
if grep -e '^copied ' -e '^summary:' "$log" >/dev/null; then
    if grep 'cannot read' "$log" >/dev/null; then
        fail "errors.log contains the normal output as well as the errors. Redirect only standard error, with 2>."
    fi
    fail "errors.log contains the normal output, not the errors. Standard error is file descriptor 2."
fi
fail "errors.log doesn't hold sync.sh's two error lines. Run ./sync.sh again with standard error redirected to errors.log."
