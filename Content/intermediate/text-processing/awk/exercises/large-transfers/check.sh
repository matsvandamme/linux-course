set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/awk
orig=/var/lib/linuxcourse/text-processing/awk-transfers.txt
out=$ws/large.txt

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create transfers.txt."
[ -f "$out" ] || fail "There's no large.txt in ~/lessons/awk yet."

want=$(mktemp)
trap 'rm -f "$want"' EXIT
while read -r _ _ user file size; do
    [ "$size" -gt 50000 ] && printf '%s %s\n' "$user" "$file"
done < "$orig" > "$want"

cmp -s "$out" "$want" && pass "All $(wc -l < "$want") large transfers. awk compared the sizes as numbers, because the fields look numeric."
[ -s "$out" ] || fail "large.txt is empty. Run your awk program without the redirection and look at what it prints."
grep -q 'limit.bin' "$out" && fail "large.txt includes limit.bin, which is exactly 50000 bytes: not larger than 50000."
awk 'NF != 2 { bad = 1 } END { exit !bad }' "$out" && fail "Each line of large.txt should be just the user and the file name, separated by one space."
extra=$(grep -vxF -f "$want" "$out" 2>/dev/null | head -n 1)
missing=$(grep -vxF -f "$out" "$want" 2>/dev/null | head -n 1)
[ -n "$extra" ] && fail "large.txt includes \"$extra\", which isn't larger than 50000 bytes. Compare the size field, \$5."
[ -n "$missing" ] && fail "large.txt is missing \"$missing\"."
fail "large.txt has the right transfers, but not once each in the order of transfers.txt."
