set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/editing/shopping.txt

[ -f "$file" ] || fail "shopping.txt is missing. Use Reset Lesson to get it back."
want='Shopping list for Saturday
- bread
- milk
- tomatoes
- washing-up liquid
- coffee'
have=$(cat "$file")
[ "$have" = "$want" ] && pass "All three typos are fixed and saved."

typos=()
grep -q 'Shoping' "$file" && typos+=("Shoping")
grep -q 'tomatos' "$file" && typos+=("tomatos")
grep -q 'cofee' "$file" && typos+=("cofee")
if [ ${#typos[@]} -eq 3 ]; then
    fail "shopping.txt hasn't changed on disk yet. Fix the typos in nano, then save with Control-S or Control-O."
fi
if [ ${#typos[@]} -gt 0 ]; then
    fail "Still to fix: ${typos[*]}."
fi
lines=$(wc -l < "$file")
fail "The typos are gone, but something else changed too ($lines lines now; there should be 6). Compare carefully with the list in the exercise."
