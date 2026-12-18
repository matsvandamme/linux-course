set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

pid=$(pgrep -o -u "$LEARNER" -x wanderer)
[ -n "$pid" ] || fail "wanderer isn't running any more. Use Reset Lesson to send it out again."
# A process's cwd link can only be read by its owner here, so read it as the learner.
place=$(runuser -u "$LEARNER" -- readlink "/proc/$pid/cwd" 2>/dev/null)
[ -n "$place" ] || fail "Couldn't read wanderer's working directory. Press Check again in a moment."

terminal_is_open || fail "Your terminal isn't connected. Start the environment, then try again."
terminal_is_in "$place" && pass "Found it: wanderer is working in $(pretty_path "$place"), and so are you. /proc/<pid>/cwd always knows."
where=$(terminal_cwds | head -n 1)
case $place in
    "$where"/*) fail "Warmer: wanderer is somewhere below $(pretty_path "$where"), but not right here. Read its cwd link instead of guessing." ;;
esac
fail "Your terminal is in $(pretty_path "$where"). Find wanderer's PID, read its cwd link in /proc, then cd there."
