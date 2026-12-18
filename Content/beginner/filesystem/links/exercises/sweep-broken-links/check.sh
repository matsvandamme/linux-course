set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/links/shortcuts
record=/var/lib/linuxcourse/links-sweep-broken-links

[ -f "$record" ] || fail "The shortcuts aren't set up. Use Reset Lesson to build them."
[ -d "$dir" ] || fail "~/lessons/links/shortcuts is gone. Use Reset Lesson to rebuild it."

lost=()
while read -r status name; do
    [ "$status" = ok ] || continue
    if [ ! -L "$dir/$name" ] || [ ! -e "$dir/$name" ]; then
        lost+=("$name")
    fi
done < "$record"
if [ ${#lost[@]} -gt 0 ]; then
    [ ${#lost[@]} -eq 1 ] && fail "${lost[0]} worked, but it's gone or broken now. Only delete the broken links; Reset Lesson rebuilds the folder."
    fail "These links worked, but they're gone or broken now: ${lost[*]}. Only delete the broken links; Reset Lesson rebuilds the folder."
fi

left=$(find "$dir" -xtype l | wc -l)
[ "$left" -eq 1 ] && fail "One broken link is still in shortcuts. find with -xtype l will name it."
[ "$left" -gt 1 ] && fail "$left broken links are still in shortcuts. find with -xtype l lists them."
pass "Only working shortcuts are left, and every one of them still leads somewhere."
