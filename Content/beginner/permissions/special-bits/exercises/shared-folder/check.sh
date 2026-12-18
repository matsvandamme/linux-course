set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/special-bits/shared

getent group crew >/dev/null || fail "The group crew doesn't exist. Use Reset Lesson to create it."
[ -d "$dir" ] || fail "There's no shared directory in ~/lessons/special-bits yet."
group=$(stat -c %G "$dir")
mode=$(stat -c %a "$dir")
sym=$(stat -c %A "$dir")
[ "$group" = crew ] || fail "shared has the group $group. Give it the group crew."
if [ "$mode" != 2770 ]; then
    [ "$mode" = 770 ] && fail "shared is $sym: the setgid bit is missing. If chmod reported no error, your shell probably isn't in crew yet (see id), so the kernel dropped the s silently."
    fail "shared is $sym ($mode). It should be rwxrws--- (2770): setgid, full access for owner and group, nothing for others."
fi
[ -e "$dir/plan.txt" ] || fail "shared is set up correctly ($sym). Now create plan.txt inside it."
pgroup=$(stat -c %G "$dir/plan.txt")
[ "$pgroup" = crew ] || fail "plan.txt has the group $pgroup: it was created before shared had setgid. Remove it and create it again."
pass "shared is $sym, and plan.txt got the group crew all by itself. Everyone in crew can now work on it."
