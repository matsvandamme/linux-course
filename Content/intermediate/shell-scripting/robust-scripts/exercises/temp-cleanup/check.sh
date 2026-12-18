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
f=$ws/work.sh
require_script "$f" work.sh

# Temporary directories the learner owns before the tests, to spot any left behind.
leftovers() { find /tmp -mindepth 1 -maxdepth 1 -type d -user "$LEARNER" ! -path "$scratch" -printf '%p\n' | sort; }
before=$(leftovers)

# first_line: the first line of $out, the temporary directory's path.
first_line() { printf '%s\n' "$out" | head -n 1; }

run "$scratch" "$f" pwd
timed_out && fail "Case \"work.sh pwd\": work.sh was still running after 5 seconds."
[ "$rc" -eq 0 ] || fail "Case \"work.sh pwd\": the exit status was $rc instead of 0."
tmpdir=$(first_line)
[[ $tmpdir == /* ]] || fail "Case \"work.sh pwd\": the first line should be the temporary directory's full path, but it was \"$(show "$tmpdir")\"."
[ "$tmpdir" != "$scratch" ] || fail "Case \"work.sh pwd\": the first line is the directory work.sh was started from, not a new temporary one. Create it with mktemp -d."
[ "$out" = "$tmpdir"$'\n'"$tmpdir" ] || fail "Case \"work.sh pwd\": expected the temporary directory twice (your echo, then pwd run inside it), but got \"$(show "$out")\"."
[ -e "$tmpdir" ] && fail "Case \"work.sh pwd\": $tmpdir still exists after work.sh finished. Remove it in an EXIT trap."

run "$scratch" "$f" sh -c 'exit 3'
[ "$rc" -eq 3 ] || fail "Case \"work.sh sh -c 'exit 3'\": the exit status was $rc; it should pass on the command's status, 3."
tmpdir=$(first_line)
[ -n "$tmpdir" ] && [ -e "$tmpdir" ] && fail "Case \"work.sh sh -c 'exit 3'\": after the command failed, $tmpdir was left behind. An EXIT trap runs whatever way the script ends."

runuser -u "$LEARNER" -- mkdir "$scratch/results"
run "$scratch" "$f" sh -c 'printf "%s\n" "$1" > "$2"' _ "two  words *" "$scratch/results/arg"
[ "$rc" -eq 0 ] || fail "Case \"arguments with spaces\": the exit status was $rc instead of 0."
got=$(cat "$scratch/results/arg" 2>/dev/null)
[ "$got" = "two  words *" ] || fail "Case \"arguments with spaces\": the command received \"$(show "$got")\" instead of \"two  words *\". Run it as \"\$@\"."

# Interrupt a long command, the way Control-C does: signal the whole process group.
runuser -u "$LEARNER" -- bash -c 'setsid "$1" sleep 30 >"$2/signal.out" 2>&1 </dev/null & echo $! >"$2/signal.pid"' _ "$f" "$scratch"
pid=$(cat "$scratch/signal.pid")
tmpdir=""
for _ in $(seq 30); do
    tmpdir=$(head -n 1 "$scratch/signal.out" 2>/dev/null)
    [ -n "$tmpdir" ] && break
    sleep 0.1
done
[ -n "$tmpdir" ] || { kill -KILL -- "-$pid" 2>/dev/null; fail "Case \"interrupted\": work.sh sleep 30 printed no directory within 3 seconds."; }
sleep 0.3
[ -d "$tmpdir" ] || { kill -KILL -- "-$pid" 2>/dev/null; fail "Case \"interrupted\": while the command was running, $tmpdir didn't exist. Create it before running the command, and remove it only at the end."; }
kill -TERM -- "-$pid" 2>/dev/null
for _ in $(seq 30); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.1
done
if kill -0 "$pid" 2>/dev/null; then
    kill -KILL -- "-$pid" 2>/dev/null
    fail "Case \"interrupted\": work.sh kept running for 3 seconds after SIGTERM. A trap on INT or TERM must end the script (with exit), not just clean up."
fi
sleep 0.2
[ -e "$tmpdir" ] && fail "Case \"interrupted\": after SIGTERM, $tmpdir was left behind. Clean up in a trap on EXIT, which bash also runs when a signal ends the script."

run "$scratch" "$f"
timed_out && fail "Case \"no command\": work.sh was still running after 5 seconds. Is it waiting for input?"
[ "$rc" -eq 2 ] || fail "Case \"no command\": the exit status was $rc instead of 2."
[ -n "$err" ] || fail "Case \"no command\": it exited with 2 but printed no usage message on standard error."

after=$(leftovers)
new=$(comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | sed '/^$/d')
[ -z "$new" ] || fail "Some run left a temporary directory behind: $(show "$(printf '%s\n' "$new" | head -n 1)"). Does the usage check come before mktemp?"

pass "However work.sh ends, success, failure or a signal, its EXIT trap removes the temporary directory."
