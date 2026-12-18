set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/what-is-a-process
answer=$ws/parent-pid

courier=$(pgrep -o -u "$LEARNER" -x courier)
[ -n "$courier" ] || fail "courier isn't running any more. Use Reset Lesson to start the lesson's processes again."
ppid=$(awk '/^PPid:/ { print $2 }' "/proc/$courier/status" 2>/dev/null)

[ -e "$answer" ] || fail "There's no parent-pid file in ~/lessons/what-is-a-process yet."
[ -f "$answer" ] || fail "parent-pid exists but isn't a regular file."
given=$(tr -d '[:space:]' < "$answer")

case $given in
    '') fail "parent-pid is empty. Put the parent's PID in it, for example with echo 1234 > parent-pid." ;;
    *[!0-9]*) fail "parent-pid should hold just a number, the PID, but it contains \"$given\"." ;;
esac

if [ "$given" = "$ppid" ]; then
    pass "Right: courier's parent is PID $ppid, $(cat "/proc/$ppid/comm" 2>/dev/null). Every process has exactly one parent."
fi
[ "$given" = "$courier" ] && fail "$given is courier's own PID. Its parent's PID is in the PPID column."
name=$(cat "/proc/$given/comm" 2>/dev/null)
case $name in
    north-station|south-station) fail "PID $given is $name, but courier isn't one of its children. Look at the tree again." ;;
esac
[ "$given" = 1 ] && fail "PID 1 is tini, the container's init. courier has a closer parent: check its PPID column."
fail "PID $given isn't courier's parent. Find courier in ps -ef and read its PPID column."
