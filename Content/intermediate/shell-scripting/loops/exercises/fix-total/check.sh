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
f=$ws/total.sh
require_script "$f" total.sh

# make NAME: writes stdin to a learner-owned fixture file in the scratch directory.
make() { runuser -u "$LEARNER" -- tee "$scratch/$1" >/dev/null; }

# expect LABEL FILE TOTAL
expect() {
    local label=$1 file=$2 want="total=$3"
    run "$scratch" "$f" "$file"
    timed_out && fail "Case \"$label\": total.sh was still running after 5 seconds."
    [ "$rc" -eq 0 ] || fail "Case \"$label\": total.sh exited with status $rc instead of 0."
    if [ "$out" = "total=0" ] && [ "$want" != "total=0" ]; then
        fail "Case \"$label\": still total=0 (expected $want). The loop adds up the numbers, but where does it run, and what happens to its variables when it ends?"
    fi
    [ "$out" = "$want" ] || fail "Case \"$label\": expected \"$want\" but got \"$(show "$out")\"."
}

printf '%s\n' 1 2 3 | make "small.txt"
expect "1, 2 and 3" small.txt 6

sum=0 nums=()
for (( i = 0; i < RANDOM % 20 + 5; i++ )); do
    nums+=($(( RANDOM % 1000 - 300 )))
done
for x in "${nums[@]}"; do sum=$(( sum + x )); done
printf '%s\n' "${nums[@]}" | make "random numbers.txt"
expect "${#nums[@]} random numbers, some negative (file name with a space)" "random numbers.txt" "$sum"

printf '%s\n%s' 5 7 | make "no-newline.txt"
expect "5 and 7, without a final newline" no-newline.txt 12

: | make "empty.txt"
expect "an empty file" empty.txt 0

pass "total.sh adds up correctly now. Reading with done < \"\$1\" keeps the loop in the script's own shell, so total survives it."
