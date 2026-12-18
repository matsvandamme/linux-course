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

ws=$LEARNER_HOME/lessons/functions
lib=$ws/lib.sh

[ -e "$lib" ] || fail "There's no lib.sh in ~/lessons/functions yet."
[ -d "$lib" ] && fail "lib.sh is a directory; it should be a file."
runuser -u "$LEARNER" -- test -r "$lib" || fail "You can't read lib.sh, so it can't be sourced. Check its permissions."
grep -q $'\r$' "$lib" && fail "lib.sh has Windows (CRLF) line endings. Convert it with: sed -i 's/\\r\$//' lib.sh"
bash -n "$lib" 2>/dev/null || fail "bash finds a syntax error in lib.sh. Run bash -n ~/lessons/functions/lib.sh to see where."

# The probe sources lib.sh, sets a few variables a careless function might overwrite, calls one
# function and reports its exit status, then any global variable it created or changed.
# The function's own output goes to the files "out" and "err".
runuser -u "$LEARNER" -- tee "$scratch/probe" >/dev/null <<'PROBE'
__lc_lib=$1 __lc_dir=$2
shift 2
source "$__lc_lib" >"$__lc_dir/source.out" 2>&1 </dev/null
if ! declare -F "$1" >/dev/null; then echo "missing"; exit 0; fi
for __lc_v in n i j x num arg item best biggest largest max result out sep value v port; do
    printf -v "$__lc_v" '%s' "sentinel-$__lc_v"
done
__lc_before=$(compgen -v | sort)
"$@" >"$__lc_dir/out" 2>"$__lc_dir/err" </dev/null
__lc_status=$?
echo "status $__lc_status"
for __lc_v in n i j x num arg item best biggest largest max result out sep value v port; do
    [ "${!__lc_v-}" = "sentinel-$__lc_v" ] || echo "global $__lc_v"
done
comm -13 <(printf '%s\n' "$__lc_before") <(compgen -v | sort) | grep -v -e '^__lc_' -e '^_$' -e '^BASH_' -e '^PIPESTATUS$' | sed 's/^/global /'
PROBE

# call FUNC ARG...: runs one call through the probe. Sets status, fout, ferr and leaks.
call() {
    rm -f "$scratch/out" "$scratch/err" "$scratch/source.out"
    run "$scratch" bash "$scratch/probe" "$lib" "$scratch" "$@"
    timed_out && fail "Calling $* was still running after 5 seconds. Is a loop never ending, or is something waiting for input?"
    [ -n "$out" ] || fail "Sourcing lib.sh and calling $1 ended the whole shell. A library must not call exit; functions end with return."
    [ "$out" = missing ] && fail "After sourcing lib.sh, there's no function called $1. Check the spelling of its name."
    [ -s "$scratch/source.out" ] && fail "Sourcing lib.sh printed \"$(show "$(head -c 200 "$scratch/source.out")")\". A library should only define functions, silently."
    status=$(sed -n 's/^status //p' <<< "$out")
    leaks=$(sed -n 's/^global //p' <<< "$out" | paste -sd ' ')
    fout=$(cat "$scratch/out")
    ferr=$(cat "$scratch/err")
}

# expect LABEL WANT SEP ITEM...
expect() {
    local label=$1 want=$2
    shift 2
    call join_by "$@"
    [ "$status" = 0 ] || fail "Case \"$label\": join_by returned status $status instead of 0."
    [ "$fout" = "$want" ] || fail "Case \"$label\": expected \"$(show "$want")\" but got \"$(show "$fout")\"."
    [ -z "$leaks" ] || fail "Case \"$label\": join_by changed the caller's variable(s): $leaks. Declare them local."
}

expect "join_by , a b c" "a,b,c" , a b c
expect "join_by ' - ' 'x y' z" "x y - z" " - " "x y" z
expect "join_by , single" "single" , single
expect "join_by / '*' -n" "*/-n" / "*" -n
expect "join_by % 50 60" "50%60" % 50 60
expect "join_by '\\n' a b" 'a\nb' '\n' a b
expect "join_by : 'two  spaces' ''" "two  spaces:" : "two  spaces" ""
w1=w$RANDOM w2=w$RANDOM
expect "join_by ++ $w1 $w2" "$w1++$w2" ++ "$w1" "$w2"
expect "join_by , (no items)" "" ,

pass "join_by keeps every item intact and treats the separator as plain text, even % and \\n."
