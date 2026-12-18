set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/proc-and-sys
file=$ws/cwd.txt
record=/var/lib/linuxcourse/system-tour-mystery

[ -f "$record" ] || fail "The mystery process isn't set up. Use Reset Lesson to start it."
target=$(cat "$record")
pid=$(cat "$ws/mystery.pid" 2>/dev/null)

[ -d "$file" ] && fail "cwd.txt is a directory. Remove it with rmdir and write the path into a file."
[ -f "$file" ] || fail "There's no cwd.txt in ~/lessons/proc-and-sys yet."

answer=$(awk 'NF { print; exit }' "$file" | sed -e 's/^[[:space:]"'"'"']*//' -e 's/[[:space:]"'"'"']*$//')
[ "$answer" != / ] && answer=${answer%/}
[ -z "$answer" ] && fail "cwd.txt is empty. Write the mystery process's working directory into it."

[ "$answer" = "$target" ] && pass "Right: process $pid is sitting in $target. Its /proc folder told you without asking the process anything."
case $answer in
    /proc/*) fail "$answer is the link itself. Where does it point? readlink or ls -l shows the target." ;;
    "$LEARNER_HOME"|"$LEARNER_HOME"/*|"~"|"~/"*) fail "That's where your own shell is, not the mystery process. Use the PID from mystery.pid." ;;
esac
fail "\"$answer\" isn't the mystery process's working directory. Look at the cwd link in /proc/PID, using the PID from mystery.pid."
