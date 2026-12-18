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
f=$ws/rect.sh
require_script "$f" rect.sh

# expect LABEL WANT ARG...
expect() {
    local label=$1 want=$2
    shift 2
    run "$scratch" "$f" "$@"
    timed_out && fail "Case \"$label\": rect.sh was still running after 5 seconds."
    [ "$rc" -eq 0 ] || fail "Case \"$label\": rect.sh $* ended with exit status $rc instead of 0."
    [ "$out" = "$want" ] || fail "Case \"$label\": expected \"$want\" but got \"$(show "$out")\"."
}

w=$(( RANDOM % 90 + 10 )) h=$(( RANDOM % 90 + 10 ))
expect "rect.sh 3 4" "area=12 perimeter=14" 3 4
expect "rect.sh $w $h" "area=$(( w * h )) perimeter=$(( 2 * (w + h) ))" "$w" "$h"
expect "rect.sh 5 (a square)" "area=25 perimeter=20" 5
expect "rect.sh 7 '' (empty height counts as missing)" "area=49 perimeter=28" 7 ""

run "$scratch" "$f"
timed_out && fail "Case \"no arguments\": rect.sh was still running after 5 seconds. Is it waiting for input?"
[ "$rc" -ne 0 ] || fail "Case \"no arguments\": rect.sh ended with exit status 0. Without a width it should print an error and exit with a non-zero status."
[ -z "$out" ] || fail "Case \"no arguments\": rect.sh printed \"$(show "$out")\" on standard output. It should only complain, on standard error."
[ -n "$err" ] || fail "Case \"no arguments\": rect.sh failed silently. Print a short usage message on standard error."

pass "Right on every case. \${2:-\$1} gave the square, and the colon made an empty height count as missing too."
