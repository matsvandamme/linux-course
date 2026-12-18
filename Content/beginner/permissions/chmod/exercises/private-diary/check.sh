set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/chmod/diary.txt

[ -f "$f" ] || fail "diary.txt is missing. Use Reset Lesson to put it back."
mode=$(stat -c %a "$f")
sym=$(stat -c %A "$f")
[ "$(stat -c %U "$f")" = learner ] || fail "diary.txt should still belong to you, but it belongs to $(stat -c %U "$f")."
case $mode in
    600) pass "diary.txt is now $sym: only you can read or change it." ;;
    666) fail "diary.txt is still $sym ($mode): anyone on the system can read and change it." ;;
    400) fail "diary.txt is $sym ($mode): private, but now you can't write in it either. Give the owner w as well." ;;
    *)   fail "diary.txt is $sym ($mode). The owner needs read and write, and nobody else anything." ;;
esac
