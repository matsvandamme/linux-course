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
f=$ws/linestats.sh
require_script "$f" linestats.sh

# make NAME: writes stdin to a learner-owned fixture file in the scratch directory.
make() { runuser -u "$LEARNER" -- tee "$scratch/$1" >/dev/null; }

# expect LABEL FILE LINES BLANK LONGEST
expect() {
    local label=$1 file=$2 want="lines=$3 blank=$4 longest=$5"
    run "$scratch" "$f" "$file"
    timed_out && fail "Case \"$label\": linestats.sh was still running after 5 seconds. Is it reading from the keyboard instead of the file?"
    [ "$rc" -eq 0 ] || fail "Case \"$label\": linestats.sh exited with status $rc instead of 0."
    [ "$out" = "$want" ] || fail "Case \"$label\": expected \"$want\" but got \"$(show "$out")\"."
}

printf '%s\n' one two three | make "simple.txt"
expect "three plain lines" simple.txt 3 0 5

# Leading spaces and backslashes change the length if read drops them.
printf '%s\n' 'short' '' '      \\deep\\' '' 'x' | make "tricky lines.txt"
expect "indents, backslashes and blank lines (file name with a space)" "tricky lines.txt" 5 2 14

printf '%s\n' 'first' 'second' | make "no-newline.txt"
printf '%s' 'the last line has no newline' | runuser -u "$LEARNER" -- tee -a "$scratch/no-newline.txt" >/dev/null
expect "last line without a newline" no-newline.txt 3 0 28

: | make "empty.txt"
expect "an empty file" empty.txt 0 0 0

n=$(( RANDOM % 40 + 10 ))
for (( i = 1; i <= n; i++ )); do
    # About one line in five is blank; the others have a random indent.
    if (( RANDOM % 5 == 0 )); then echo; else printf '%*sword%s\n' $(( RANDOM % 6 )) '' "$RANDOM"; fi
done | make "random.txt"
b=$(grep -c '^$' "$scratch/random.txt")
longest=$(awk '{ if (length($0) > m) m = length($0) } END { print m + 0 }' "$scratch/random.txt")
expect "$n random lines" random.txt "$n" "$b" "$longest"

run "$scratch" "$f" "missing.txt"
timed_out && fail "Case \"missing file\": linestats.sh was still running after 5 seconds."
[ "$rc" -eq 1 ] || fail "Case \"missing file\": the exit status was $rc instead of 1."
[ -z "$out" ] || fail "Case \"missing file\": it printed \"$(show "$out")\" on standard output. The error message belongs on standard error."
[ -n "$err" ] || fail "Case \"missing file\": it exited with status 1 but printed no error message on standard error."

pass "Every line counted at its true length, even the last one without a newline: IFS= and -r keep the line exactly as it is."
