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

bin=$LEARNER_HOME/bin
f=$bin/whereami

if [ ! -e "$f" ]; then
    [ -e "$bin/whereami.sh" ] && fail "Found ~/bin/whereami.sh. Commands don't need an extension: name it just whereami."
    [ -e "$LEARNER_HOME/lessons/first-script/whereami" ] && fail "whereami is in your lesson folder. Commands you want on your PATH go in ~/bin."
    [ -d "$bin" ] || fail "There's no ~/bin directory yet. Create it, then put whereami inside."
fi
require_script "$f" "~/bin/whereami"

# A fresh login shell reads ~/.profile, which puts ~/bin on PATH when the directory exists.
run / bash -lc 'type -P whereami'
[ "$out" = "$f" ] || fail "A new login shell doesn't find whereami in ~/bin (type -P found: $(show "$out")). Did ~/.profile change?"

for dir in /etc /tmp; do
    run "$dir" bash -lc whereami
    timed_out && fail "whereami was still running after 5 seconds when started from $dir."
    [ "$rc" -eq 0 ] || fail "Started from $dir, whereami ended with exit status $rc instead of 0."
    [ "$out" = "learner"$'\n'"$dir" ] || fail "Started from $dir, whereami printed \"$(show "$out")\", but should print \"learner⏎$dir\": whoami, then pwd."
done

pass "whereami works from any directory: bash searched your PATH, found it in ~/bin, and it ran where you were."
