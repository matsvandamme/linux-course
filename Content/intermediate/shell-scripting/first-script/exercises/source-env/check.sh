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

ws=$LEARNER_HOME/lessons/first-script
f=$ws/project-env.sh
proj=$ws/project

[ -e "$f" ] || fail "There's no project-env.sh in ~/lessons/first-script yet."
[ -d "$f" ] && fail "project-env.sh is a directory; it should be a file."
[ -d "$proj" ] || fail "The folder ~/lessons/first-script/project is missing. Create it again with mkdir, or use Reset Lesson."
runuser -u "$LEARNER" -- test -r "$f" || fail "You can't read project-env.sh, so it can't be sourced. Check its permissions."
grep -q $'\r$' "$f" && fail "project-env.sh has Windows (CRLF) line endings. Convert it with: sed -i 's/\\r\$//' project-env.sh"

# Source the file in a fresh bash, started from another directory, and report what changed.
probe='cd "$2" || exit 9
source "$1" >/dev/null 2>&1
printf "%s\n" "$PWD" "${PROJECT_DIR-<unset>}"
if printenv PROJECT_DIR >/dev/null; then echo exported; else echo "not exported"; fi'

for start in / /tmp; do
    run / bash -c "$probe" _ "$f" "$start"
    timed_out && fail "Sourcing project-env.sh was still running after 5 seconds. Is something in it waiting for input?"
    [ -n "$out" ] || fail "Sourcing project-env.sh ended the whole shell. A file meant to be sourced must not call exit: in your terminal, that would close it."
    { IFS= read -r where; IFS= read -r value; IFS= read -r exported; } <<< "$out"
    [ "$value" = "<unset>" ] && fail "After sourcing project-env.sh, PROJECT_DIR isn't set."
    [[ $value == "~"* ]] && fail "PROJECT_DIR contains a literal ~ (\"$value\"). Inside quotes, ~ isn't expanded: use \$HOME, or the full path."
    [ "$value" = "$proj" ] || fail "PROJECT_DIR is \"$(show "$value")\", but it should be the full path $proj."
    [ "$exported" = exported ] || fail "PROJECT_DIR is set, but not exported, so the programs you start can't see it. Use export."
    [ "$where" = "$proj" ] || fail "Sourced from $start, project-env.sh left the shell in $(pretty_path "$where") instead of ~/lessons/first-script/project. Use an absolute path (or ~) with cd."
done

pass "Sourced, project-env.sh changed your shell itself: its directory and its environment. Run as ./project-env.sh, it would only have changed a child process."
