set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/structured-data
store=/var/lib/linuxcourse/text-processing
out=$ws/joined.csv

[ -s "$store/structured-orders.csv" ] || fail "The exercise isn't set up. Use Reset Lesson to create the CSV files."
[ -f "$out" ] || fail "There's no joined.csv in ~/lessons/structured-data yet."

# Expected lines, computed with a lookup table rather than join; order doesn't matter.
want=$(mktemp); got=$(mktemp)
trap 'rm -f "$want" "$got"' EXIT
awk -F, 'NR == FNR { name[$1] = $2; next } $1 in name { print $1 "," name[$1] "," $2 }' \
    "$store/structured-customers.csv" "$store/structured-orders.csv" | LC_ALL=C sort > "$want"
LC_ALL=C sort "$out" > "$got"

cmp -s "$got" "$want" && pass "All $(wc -l < "$want") orders with their customer's name. join only works because both inputs were sorted on the id."
[ -s "$out" ] || fail "joined.csv is empty. Without -t, join splits on blanks and compares whole lines; and it needs both files sorted."
awk -F, 'NF != 3 { bad = 1 } END { exit !bad }' "$out" && fail "Each line of joined.csv should have three fields: id,name,item. Use -t, so join splits and joins on commas."
grep -Eq '^c3[13],' "$out" && fail "joined.csv includes orders for c31 or c33, which have no customer. Leave unpaired lines out."
[ "$(wc -l < "$got")" -lt "$(wc -l < "$want")" ] && fail "joined.csv has only $(wc -l < "$got") of the $(wc -l < "$want") orders. Unsorted input makes join miss pairs: sort both files first."
fail "joined.csv doesn't match the orders and customers. Join customers.csv and orders.csv on their first field."
