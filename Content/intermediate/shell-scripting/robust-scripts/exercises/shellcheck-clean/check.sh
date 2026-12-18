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

ws=$LEARNER_HOME/lessons/robust-scripts
f=$ws/report.sh
require_script "$f" report.sh

# 1. ShellCheck must have nothing left to say.
codes=$(runuser -u "$LEARNER" -- shellcheck -f gcc "$f" 2>&1 | grep -o 'SC[0-9]*' | sort -u | paste -sd ' ')
runuser -u "$LEARNER" -- shellcheck "$f" >/dev/null 2>&1 \
    || fail "shellcheck still reports: ${codes:-an error}. Run shellcheck ~/lessons/robust-scripts/report.sh and look each code up."

# 2. And the script must still work, also on awkward names.
make_logs() {
    local dir=$1
    shift
    runuser -u "$LEARNER" -- mkdir -p "$dir"
    while (( $# > 1 )); do
        local name=$1 lines=$2
        shift 2
        seq "$lines" | runuser -u "$LEARNER" -- tee "$dir/$name" >/dev/null
    done
}
# expect LABEL DIR WANT
expect() {
    run "$scratch" "$f" "$2"
    timed_out && fail "Case \"$1\": report.sh was still running after 5 seconds."
    [ "$rc" -eq 0 ] || fail "Case \"$1\": the exit status was $rc instead of 0."
    [ "$out" = "$3" ] || fail "Case \"$1\": expected \"$(show "$3")\" but got \"$(show "$out")\"."
}

a=$(( RANDOM % 9 + 1 )) b=$(( RANDOM % 9 + 1 ))
make_logs "$scratch/plain" app.log "$a" db.log "$b" notes.txt 5
expect "two logs and a .txt file" "$scratch/plain" "app.log: $a lines"$'\n'"db.log: $b lines"$'\n'"total: $(( a + b )) lines"

make_logs "$scratch/my logs" "access log.log" 3 "error log.log" 2
expect "names with spaces, in a folder with a space" "$scratch/my logs" "access log.log: 3 lines"$'\n'"error log.log: 2 lines"$'\n'"total: 5 lines"

make_logs "$scratch/none" readme.txt 1
expect "no .log files at all" "$scratch/none" "total: 0 lines"

run "$scratch" "$f" "$scratch/does not exist"
timed_out && fail "Case \"a missing folder\": report.sh was still running after 5 seconds."
[ "$rc" -ne 0 ] || fail "Case \"a missing folder\": report.sh exited with status 0. When cd fails, the script must stop with a non-zero status (cd … || exit)."
[[ $out == *lines* ]] && fail "Case \"a missing folder\": after cd failed, report.sh carried on and printed \"$(show "$out")\". Stop when cd fails."

pass "shellcheck is silent and report.sh copes with spaces, empty folders and missing folders."
