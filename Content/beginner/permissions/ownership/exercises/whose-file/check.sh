set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/ownership
dir=$ws/answer
record=/var/lib/linuxcourse/ownership-mystery

[ -f "$record" ] && [ -f "$ws/mystery.txt" ] || fail "mystery.txt is missing. Use Reset Lesson to put it back."
read -r owner group < "$record"

wrong_owner=$(find "$dir" -maxdepth 1 -name 'owner-*' ! -name "owner-$owner" -printf '%f\n' 2>/dev/null | head -n 1)
wrong_group=$(find "$dir" -maxdepth 1 -name 'group-*' ! -name "group-$group" -printf '%f\n' 2>/dev/null | head -n 1)
[ -n "$wrong_owner" ] && fail "$wrong_owner isn't right. The owner is the third column of ls -l. Remove it with rm and try again."
[ -n "$wrong_group" ] && fail "$wrong_group isn't right. The group is the fourth column of ls -l. Remove it with rm and try again."

has_owner=no; has_group=no
[ -e "$dir/owner-$owner" ] && has_owner=yes
[ -e "$dir/group-$group" ] && has_group=yes
[ $has_owner = yes ] && [ $has_group = yes ] && pass "Right: mystery.txt belongs to the user $owner and the group $group. Neither of them is you."
[ $has_owner = yes ] && fail "The owner is right. Now add the group-NAME file too."
[ $has_group = yes ] && fail "The group is right. Now add the owner-NAME file too."
fail "The answer folder is still empty. Start with ls -l ~/lessons/ownership/mystery.txt."
