set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# --- Helpers shared by this module's checks -------------------------------------------------
# show TEXT: flattens output to one short line for a message (newlines become ⏎).
show() {
    local s=${1//$'\n'/⏎}
    [ -z "$s" ] && s="(nothing)"
    [ "${#s}" -gt 70 ] && s="${s:0:67}..."
    printf '%s' "$s"
}

# require_script PATH NAME: fails with a friendly message unless PATH is an executable bash script.
require_script() {
    local f=$1 n=$2 first=
    [ -e "$f" ] || [ -L "$f" ] || fail "There's no $n yet."
    [ -d "$f" ] && fail "$n is a directory; it should be a file."
    [ -s "$f" ] || fail "$n is empty."
    runuser -u "$LEARNER" -- test -r "$f" || fail "You can't read $n, so bash couldn't run it. Check its permissions."
    IFS= read -r first < "$f"
    [[ $first == *$'\r' ]] && fail "$n has Windows (CRLF) line endings, so the kernel looks for an interpreter called \"bash\\r\". Convert it with: sed -i 's/\\r\$//' $n"
    [[ $first == '#!'* ]] || fail "The first line of $n must be a shebang such as #!/bin/bash; it is: $(show "$first")"
    if ! [[ $first =~ ^#![[:space:]]*(/usr)?/bin/bash([[:space:]]|$) || $first =~ ^#![[:space:]]*/usr/bin/env[[:space:]]+bash([[:space:]]|$) ]]; then
        fail "$n's shebang is \"$first\", which doesn't run bash. Use #!/bin/bash."
    fi
    runuser -u "$LEARNER" -- test -x "$f" || fail "$n isn't executable yet, so it can't be run as a command. Give it the execute bit."
    bash -n "$f" 2>/dev/null || fail "bash finds a syntax error in $n. Run bash -n $n to see where."
}

# run DIR CMD [ARG...]: runs CMD as the learner in DIR with a 5-second limit. Its input is
# the file named by $stdin, or nothing.
# Sets out (stdout), err (stderr) and rc (exit status; 124 means it was still running).
run() {
    local dir=$1 ef
    shift
    ef=$(mktemp)
    out=$(cd "$dir" && runuser -u "$LEARNER" -- timeout -k 1 5 "$@" 2>"$ef" <"${stdin:-/dev/null}")
    rc=$?
    err=$(cat "$ef")
    rm -f "$ef"
}

# timed_out: true when the last run hit the 5-second limit.
timed_out() { [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; }

# scratch: a fresh directory the learner owns, removed when the check ends.
scratch=$(runuser -u "$LEARNER" -- mktemp -d /tmp/check.XXXXXX)
trap 'rm -rf "$scratch"' EXIT
# --------------------------------------------------------------------------------------------

ws=$LEARNER_HOME/lessons/conditions
f=$ws/classify.sh
require_script "$f" classify.sh

# Fixtures, all owned by the learner. Names with spaces catch unquoted [ ] tests.
n=$RANDOM
runuser -u "$LEARNER" -- bash -c '
    cd "$1" || exit 1
    mkdir "my dir"
    : > "empty file.txt"
    echo "some text" > "notes $2.txt"
    ln -s "my dir" "link to dir"
    ln -s "nowhere $2" "broken link"
' _ "$scratch" "$n" || fail "Couldn't prepare the test files. Try again."

# expect LABEL WANT STATUS PATH
expect() {
    local label=$1 want=$2 status=$3 path=$4
    run "$scratch" "$f" "$path"
    timed_out && fail "Case \"$label\": classify.sh was still running after 5 seconds."
    [ "$out" = "$want" ] || fail "Case \"$label\": expected \"$want\" but got \"$(show "$out")\"."
    [ "$rc" -eq "$status" ] || fail "Case \"$label\": it printed $want, but the exit status was $rc instead of $status."
}

expect "a directory" directory 0 /etc
expect "a directory with a space" directory 0 "my dir"
expect "a symlink to a directory" directory 0 "link to dir"
expect "an empty file with a space" empty 0 "empty file.txt"
expect "a file with text" file 0 "notes $n.txt"
expect "a file given by full path" file 0 /etc/hostname
expect "a device, /dev/null" other 0 /dev/null
expect "a path that doesn't exist" missing 1 "nothing here $n"
expect "a broken symlink" missing 1 "broken link"

run "$scratch" "$f"
timed_out && fail "Case \"no argument\": classify.sh was still running after 5 seconds. Is it waiting for input?"
[ "$rc" -eq 2 ] || fail "Case \"no argument\": the exit status was $rc instead of 2."
[ -z "$out" ] || fail "Case \"no argument\": it printed \"$(show "$out")\" on standard output; the usage message belongs on standard error (>&2)."
[ -n "$err" ] || fail "Case \"no argument\": it exited with status 2 but printed no usage message on standard error."

run "$scratch" "$f" a b
[ "$rc" -eq 2 ] && [ -z "$out" ] || fail "Case \"two arguments\": expected exit status 2 and a usage message on standard error, got status $rc and \"$(show "$out")\"."

pass "Every case classified correctly. The order of your tests matters: -e, then -d, then the -f checks."
