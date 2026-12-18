set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/chown-and-sudo/config

for f in app.conf app.key; do
    [ -f "$dir/$f" ] || fail "config/$f is missing. Use Reset Lesson to put it back."
done
done_count=0
for f in app.conf app.key; do
    own=$(stat -c '%U:%G' "$dir/$f")
    case $own in
        root:root) done_count=$((done_count + 1)) ;;
        root:*) fail "config/$f now belongs to root, but its group is still ${own#root:}. Set the group to root as well." ;;
        learner:learner) ;;
        *) fail "config/$f belongs to $own. It should be root:root." ;;
    esac
done
[ $done_count -eq 2 ] && pass "Both files belong to root:root now. You can still read app.conf (other has r), but app.key is root's alone."
[ $done_count -eq 1 ] && fail "One file is done. Hand over the other one too."
fail "Both files still belong to you. Changing the owner needs root."
