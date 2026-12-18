set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/command-anatomy

stray=()
[ -e "$ws/shopping" ] && stray+=("shopping")
[ -e "$ws/list.txt" ] && stray+=("list.txt")

if [ -f "$ws/shopping list.txt" ]; then
    if [ ${#stray[@]} -gt 0 ]; then
        pass "shopping list.txt is there. You also have ${stray[*]} left over from an unquoted try; you can delete them with rm."
    fi
    pass "One file, with the space kept inside its name."
fi
if [ ${#stray[@]} -eq 2 ]; then
    fail "You created two files, shopping and list.txt, because the shell split the name at the space. Quote the whole name."
fi
fail "There's no file called \"shopping list.txt\" in ~/lessons/command-anatomy yet."
