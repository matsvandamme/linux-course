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

ws=$LEARNER_HOME/lessons/conditions
f=$ws/semver.sh
require_script "$f" semver.sh

# valid LABEL VERSION MAJOR MINOR PATCH
valid() {
    local label=$1 v=$2 want="major=$3 minor=$4 patch=$5"
    run "$scratch" "$f" "$v"
    timed_out && fail "Case \"$label\": semver.sh was still running after 5 seconds."
    [ "$rc" -eq 0 ] || fail "Case \"$label\": '$v' is valid, but semver.sh exited with status $rc."
    [ "$out" = "$want" ] || fail "Case \"$label\": for '$v' expected \"$want\" but got \"$(show "$out")\"."
}
# invalid LABEL [VERSION]: no argument at all when VERSION is left out
invalid() {
    local label=$1 v=${2-} first
    shift
    run "$scratch" "$f" "$@"
    timed_out && fail "Case \"$label\": semver.sh was still running after 5 seconds."
    [ "$rc" -eq 1 ] || fail "Case \"$label\": '$v' is not a valid version, so the exit status should be 1, not $rc."
    [ -z "$out" ] || fail "Case \"$label\": '$v' is invalid, but semver.sh printed \"$(show "$out")\" on standard output. Errors go to standard error."
    first=${err%%$'\n'*}
    first=${first%"${first##*[! ]}"}
    local want="invalid version: $v"
    want=${want%"${want##*[! ]}"}
    [ "$first" = "$want" ] || fail "Case \"$label\": on standard error, expected \"$want\" but got \"$(show "$first")\"."
}

a=$(( RANDOM % 50 )) b=$(( RANDOM % 500 )) c=$(( RANDOM % 5000 ))
valid "1.22.3" 1.22.3 1 22 3
valid "0.0.0" 0.0.0 0 0 0
valid "$a.$b.$c" "$a.$b.$c" "$a" "$b" "$c"
invalid "only two parts" 10.4
invalid "four parts" 1.2.3.4
invalid "a leading v" v1.2.3
invalid "a letter" 1.2.x
invalid "a dot that isn't a dot" 1x2x3
invalid "a trailing space" "1.2.3 "
invalid "an empty argument" ""
invalid "no argument"

pass "Valid versions split, everything else refused. Anchoring with ^ and \$ and escaping the dots is what made it strict."
