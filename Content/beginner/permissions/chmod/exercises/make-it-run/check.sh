set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/chmod/hello.sh

[ -f "$f" ] || fail "hello.sh is missing. Use Reset Lesson to put it back."
mode=$(stat -c %a "$f")
sym=$(stat -c %A "$f")
out=$(runuser -u learner -- "$f" 2>/dev/null)
case $mode in
    755)
        [ "$out" = "Hello from a script!" ] || fail "hello.sh has the right mode, but it doesn't print its greeting any more. Use Reset Lesson to restore it."
        pass "hello.sh is $sym: everyone can run it, and only you can change it. Try ./hello.sh." ;;
    644) fail "hello.sh is still $sym ($mode): nobody can run it yet." ;;
    744|700) fail "hello.sh is $sym ($mode): you can run it, but the group and others can't yet." ;;
    775|777|757|767) fail "hello.sh is $sym ($mode): that lets others change your script too. Only the owner should have w." ;;
    *) fail "hello.sh is $sym ($mode). Everyone should be able to read and run it, and only you to change it." ;;
esac
