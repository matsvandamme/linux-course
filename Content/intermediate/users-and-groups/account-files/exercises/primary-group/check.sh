set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/account-files/primary-group
record=/var/lib/linuxcourse/account-files-group

[ -f "$record" ] || fail "The puzzle isn't set up. Use Reset Lesson to create it."
target=$(cat "$record")
gid=$(getent group "$target" | cut -d: -f3)

[ -e "$dir/$target" ] && pass "Right: dana's primary GID is $gid, and the group database names it $target."
other=$(find "$dir" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | head -n 1)
if [ -n "$other" ]; then
    [ "$other" = dana ] && fail "dana doesn't have a group of her own. Take the GID from field 4 of her passwd line and look it up in the group database."
    [ "$other" = "$gid" ] && fail "$gid is the GID. Name the file after the group that has that number."
    fail "\"$other\" isn't dana's primary group. Remove it with rm and look again."
fi
fail "The primary-group folder is still empty. Start with getent passwd dana."
