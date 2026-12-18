set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/permission-bits
dir=$ws/readable

[ -d "$ws/memos" ] || fail "The memos folder is missing. Use Reset Lesson to put it back."
# The puzzle only works with the memos as setup made them.
for want in "memo1.txt 600 root root" "memo2.txt 640 root learner" "memo3.txt 644 root root" \
            "memo4.txt 44 learner learner" "memo5.txt 604 root learner"; do
    set -- $want
    [ "$(stat -c '%a %U %G' "$ws/memos/$1" 2>/dev/null)" = "$2 $3 $4" ] \
        || fail "$1 isn't as it started any more. Use Reset Lesson to restore the memos, then predict without changing them."
done

expected=(memo2.txt memo3.txt)
for f in memo1.txt memo4.txt memo5.txt; do
    if [ -e "$dir/$f" ]; then
        fail "You can't actually read $f. Work out which class you're in for it: owner, group or other? Then remove readable/$f."
    fi
done
found=0
for f in "${expected[@]}"; do
    [ -e "$dir/$f" ] && found=$((found + 1))
done
[ $found -eq 2 ] && pass "Exactly right. memo3.txt lets you in through \"other\", memo2.txt through your group, and memo5.txt locks you out even though \"other\" may read it."
[ $found -eq 1 ] && fail "One of the readable memos is still missing from readable/. Check each memo with stat -c '%A %U %G %n'."
fail "readable/ is still empty. Start with stat -c '%A %U %G %n' ~/lessons/permission-bits/memos/*."
