set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/navigation-treasure

[ -f "$record" ] || fail "The maze isn't set up. Use Reset Lesson to build it."
target=$(cat "$record")
terminal_is_open || fail "Your terminal isn't connected. Start the environment, then try again."
terminal_is_in "$target" && pass "Found it! treasure.txt is right here. Try cat treasure.txt."

where=$(terminal_cwds | head -n 1)
case "$target" in
    "$where"/*) fail "Warmer: the treasure is somewhere below $(pretty_path "$where"). Keep going." ;;
esac
case "$where" in
    "$LEARNER_HOME/lessons/navigation/maze"/*) fail "Not in $(pretty_path "$where"). Back out with cd .. and try another way." ;;
esac
fail "Your terminal is in $(pretty_path "$where"). Start from ~/lessons/navigation/maze."
