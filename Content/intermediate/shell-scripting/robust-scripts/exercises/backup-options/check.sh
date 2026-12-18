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
f=$ws/mkbackup.sh
require_script "$f" mkbackup.sh

# fresh: an empty case directory with three sample files, owned by the learner.
case_dir=$scratch/case
fresh() {
    rm -rf "$case_dir"
    runuser -u "$LEARNER" -- bash -c '
        mkdir "$1" && cd "$1" || exit 1
        echo "one $2" > one.txt
        printf "%s\n" "two" "words $2" > "two  words.txt"
        echo "dash $2" > -dash.txt
    ' _ "$case_dir" "$RANDOM" || fail "Couldn't prepare the test files. Try again."
}
# files: the names in the case directory, sorted, separated by |
files() { (cd "$case_dir" && find . -mindepth 1 -printf '%P\n' | sort | paste -sd '|'); }
# same A B: the two files in the case directory have identical content
same() { cmp -s -- "$case_dir/$1" "$case_dir/$2"; }

fresh
run "$case_dir" "$f" "two  words.txt"
timed_out && fail "Case \"mkbackup.sh 'two  words.txt'\": mkbackup.sh was still running after 5 seconds."
[ "$rc" -eq 0 ] || fail "Case \"mkbackup.sh 'two  words.txt'\": the exit status was $rc instead of 0."
[ -f "$case_dir/two  words.txt.bak" ] || fail "Case \"mkbackup.sh 'two  words.txt'\": no 'two  words.txt.bak' was created. Files there now: $(show "$(files)")."
same "two  words.txt" "two  words.txt.bak" || fail "Case \"mkbackup.sh 'two  words.txt'\": the backup's content differs from the original."
[ -z "$out" ] || fail "Case \"mkbackup.sh 'two  words.txt'\": without -v it should print nothing, but printed \"$(show "$out")\"."

fresh
run "$case_dir" "$f" -v -s .old one.txt "two  words.txt"
want="one.txt -> one.txt.old"$'\n'"two  words.txt -> two  words.txt.old"
[ "$rc" -eq 0 ] || fail "Case \"-v -s .old one.txt 'two  words.txt'\": the exit status was $rc instead of 0."
[ "$out" = "$want" ] || fail "Case \"-v -s .old one.txt 'two  words.txt'\": expected \"$(show "$want")\" but got \"$(show "$out")\"."
same one.txt one.txt.old && same "two  words.txt" "two  words.txt.old" || fail "Case \"-v -s .old …\": the .old copies are missing or differ from the originals."

fresh
run "$case_dir" "$f" -vs.orig one.txt
[ "$rc" -eq 0 ] && [ "$out" = "one.txt -> one.txt.orig" ] && same one.txt one.txt.orig \
    || fail "Case \"-vs.orig one.txt\" (options bundled together): expected \"one.txt -> one.txt.orig\" and status 0, got \"$(show "$out")\" and status $rc. getopts handles bundled options for you."

fresh
run "$case_dir" "$f" -- -dash.txt
[ "$rc" -eq 0 ] && same -dash.txt -dash.txt.bak \
    || fail "Case \"-- -dash.txt\": expected a copy called -dash.txt.bak and status 0, got status $rc. After --, getopts stops, and cp needs -- too."

for bad in "-s" "-x one.txt" ""; do
    fresh
    # shellcheck disable=SC2086 # the words of $bad are meant to be split
    run "$case_dir" "$f" $bad
    label="mkbackup.sh $bad"
    [ -z "$bad" ] && label="no arguments"
    timed_out && fail "Case \"$label\": mkbackup.sh was still running after 5 seconds. Is it waiting for input?"
    [ "$rc" -eq 2 ] || fail "Case \"$label\": the exit status was $rc instead of 2 (wrong usage)."
    [ -n "$err" ] || fail "Case \"$label\": it exited with 2 but printed no usage message on standard error."
    [ -z "$out" ] || fail "Case \"$label\": messages about wrong usage belong on standard error, but it printed \"$(show "$out")\" on standard output."
    [ "$(files)" = "-dash.txt|one.txt|two  words.txt" ] || fail "Case \"$label\": it should make no copies on wrong usage, but the folder now holds: $(show "$(files)")."
done

fresh
run "$case_dir" "$f" -v missing.txt one.txt
[ "$rc" -eq 1 ] || fail "Case \"-v missing.txt one.txt\": the exit status was $rc instead of 1."
[ -n "$err" ] || fail "Case \"-v missing.txt one.txt\": it printed no error about missing.txt on standard error."
[ "$out" = "one.txt -> one.txt.bak" ] && same one.txt one.txt.bak \
    || fail "Case \"-v missing.txt one.txt\": after the missing file it should still back up one.txt and print \"one.txt -> one.txt.bak\"; it printed \"$(show "$out")\"."

pass "mkbackup.sh parses its options with getopts, refuses wrong usage with status 2, and reports a missing file without giving up on the rest."
