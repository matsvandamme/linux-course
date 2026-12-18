set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/text-tools
out=$ws/emails.txt

[ -f "$ws/users.csv" ] || fail "users.csv is missing. Use Reset Lesson to bring it back."
[ -f "$out" ] || fail "There's no emails.txt in ~/lessons/text-tools yet."
want=$(awk -F , '{ print tolower($3) }' "$ws/users.csv")
have=$(cat "$out")
[ "$have" = "$want" ] && pass "Eight addresses, one per line, all in lower case. cut picked the column and tr changed the case."

[ -z "$have" ] && fail "emails.txt is empty. Check the pipeline prints the addresses before you add > emails.txt."
[ "$have" = "$(awk -F , '{ print $3 }' "$ws/users.csv")" ] && fail "Right column, but some addresses still have capitals. Send cut's output through tr 'A-Z' 'a-z'."
grep -q ',' "$out" && fail "emails.txt still contains commas, so it has more than the e-mail column. Use cut -d , -f 3."
grep -q '@' "$out" || fail "emails.txt has no @ in it: that's the wrong column. The e-mail address is field 3."
[ "$(sort <<< "$have")" = "$(sort <<< "$want")" ] && fail "The addresses are right but in a different order. Keep the order of users.csv: don't sort them."
fail "emails.txt should hold exactly the eight addresses from field 3, in lower case, one per line."
