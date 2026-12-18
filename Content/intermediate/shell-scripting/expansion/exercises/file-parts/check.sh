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

ws=$LEARNER_HOME/lessons/expansion
f=$ws/parts.sh
require_script "$f" parts.sh

# Files an unquoted * or word splitting would trip over, in the directory the tests run from.
runuser -u "$LEARNER" -- touch "$scratch/a.csv" "$scratch/b.csv" "$scratch/notes.txt"

# expect LABEL PATH DIR NAME BASE EXT
expect() {
    local label=$1 path=$2 want
    want=$(printf '%s\n' "$3" "$4" "$5" "$6")
    run "$scratch" "$f" "$path"
    timed_out && fail "Case \"$label\": parts.sh was still running after 5 seconds."
    [ "$rc" -eq 0 ] || fail "Case \"$label\": parts.sh '$path' ended with exit status $rc instead of 0."
    [ "$out" = "$want" ] || fail "Case \"$label\": for '$path' expected \"$(show "$want")\" but got \"$(show "$out")\"."
}

n=$RANDOM
expect "simple path" /home/learner/photos/holiday.beach.jpg /home/learner/photos holiday.beach.jpg holiday.beach jpg
expect "another path" "/srv/build-$n/report-$n.v2.txt" "/srv/build-$n" "report-$n.v2.txt" "report-$n.v2" txt
expect "relative path" ./archive.tar.gz . archive.tar.gz archive.tar gz
expect "double space in the name" "docs/My  Report.final.pdf" docs "My  Report.final.pdf" "My  Report.final" pdf
expect "a * in the name" "/tmp/data/*.csv" /tmp/data "*.csv" "*" csv
expect "a name starting with a dash" "/opt/tools/-n.sh" /opt/tools "-n.sh" "-n" sh

run "$scratch" "$f"
timed_out && fail "Case \"no argument\": parts.sh was still running after 5 seconds. Is it waiting for input?"
[ "$rc" -ne 0 ] || fail "Case \"no argument\": parts.sh ended with exit status 0. Without a path it should print an error and exit with a non-zero status."
[ -z "$out" ] || fail "Case \"no argument\": parts.sh printed \"$(show "$out")\" on standard output. It should only complain, on standard error."

pass "All six paths split correctly, spaces, * and dashes included, and a missing argument is refused."
