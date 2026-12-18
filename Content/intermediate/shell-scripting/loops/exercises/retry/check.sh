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

ws=$LEARNER_HOME/lessons/loops
f=$ws/retry.sh
require_script "$f" retry.sh

# A helper that fails until it has been called N times, counting calls in a file.
runuser -u "$LEARNER" -- bash -c 'cat > "$1/flaky" && chmod +x "$1/flaky" && mkdir "$1/dir with space"' _ "$scratch" <<'HELPER' || fail "Couldn't prepare the test helper. Try again."
#!/bin/bash
# flaky COUNTER N: succeeds only from the Nth call on.
calls=$(( $(cat "$1" 2>/dev/null || echo 0) + 1 ))
echo "$calls" > "$1"
(( calls >= $2 ))
HELPER

# expect LABEL STATUS WANT ARG...
expect() {
    local label=$1 status=$2 want=$3
    shift 3
    run "$scratch" "$f" "$@"
    timed_out && fail "Case \"$label\": retry.sh was still running after 5 seconds. Does the loop stop after MAX attempts and after a success?"
    [ "$out" = "$want" ] || fail "Case \"$label\": expected \"$(show "$want")\" but got \"$(show "$out")\"."
    [ "$rc" -eq "$status" ] || fail "Case \"$label\": the output was right, but the exit status was $rc instead of $status."
}

expect "retry.sh 3 true" 0 "attempt 1" 3 true
expect "retry.sh 2 false" 1 "attempt 1"$'\n'"attempt 2" 2 false
k=$(( RANDOM % 4 + 2 )) want=""
for (( i = 1; i <= k; i++ )); do want+="attempt $i"$'\n'; done
expect "retry.sh 9 flaky (succeeds on try $k)" 0 "${want%$'\n'}" 9 "$scratch/flaky" "$scratch/calls" "$k"
calls=$(cat "$scratch/calls" 2>/dev/null)
[ "$calls" = "$k" ] || fail "Case \"retry.sh 9 flaky\": the command ran $calls times instead of $k. Stop as soon as it succeeds."
rm -f "$scratch/calls"
expect "retry.sh 3 flaky (never succeeds in time)" 1 "attempt 1"$'\n'"attempt 2"$'\n'"attempt 3" 3 "$scratch/flaky" "$scratch/calls" 99
expect "retry.sh 2 test -d 'dir with space'" 0 "attempt 1" 2 test -d "dir with space"
expect "retry.sh 1 echo 'hello   there'" 0 "attempt 1"$'\n'"hello   there" 1 echo "hello   there"
expect "retry.sh 0 true (no attempts allowed)" 1 "" 0 true

pass "retry.sh stops at the first success and gives up after MAX attempts, passing \"\$@\" through untouched."
