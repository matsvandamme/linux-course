set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/account-files/uid-owner
record=/var/lib/linuxcourse/account-files-uid

[ -f "$record" ] || fail "The puzzle isn't set up. Use Reset Lesson to create it."
target=$(cat "$record")
uid=$(getent passwd "$target" | cut -d: -f3)

[ -e "$dir/$target" ] && pass "Right: $target has UID $uid. getent passwd $uid finds it in one step."
other=$(find "$dir" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | head -n 1)
if [ -n "$other" ]; then
    if [[ $other =~ ^[0-9]+$ ]]; then
        fail "\"$other\" is a number. Name the file after the account that owns UID $uid, not the UID itself."
    fi
    fail "\"$other\" isn't the account with UID $uid. Field 3 of each passwd line is the UID; remove the wrong file with rm."
fi
fail "The uid-owner folder is still empty. Read question.txt, then look the number up in the passwd database."
