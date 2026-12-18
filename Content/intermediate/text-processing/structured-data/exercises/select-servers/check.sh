set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/structured-data
orig=/var/lib/linuxcourse/text-processing/structured-inventory.json
out=$ws/prod-web.txt

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create inventory.json."
[ -f "$out" ] || fail "There's no prod-web.txt in ~/lessons/structured-data yet."

want=$(mktemp)
trap 'rm -f "$want"' EXIT
jq -r 'map(select(.role == "web" and .env == "prod"))[].name' "$orig" > "$want" 2>/dev/null

cmp -s "$out" "$want" && pass "$(wc -l < "$want") production web servers. select() kept the objects, .name picked the field and -r dropped the quotes."
[ -s "$out" ] || fail "prod-web.txt is empty. Run your jq filter without the redirection and look at what it prints."
grep -q '"' "$out" && fail "prod-web.txt has quotes around the names. jq's -r option prints strings raw."
grep -q '[{}]' "$out" && fail "prod-web.txt contains JSON objects. Finish the filter with | .name."
extra=$(grep -vxF -f "$want" "$out" 2>/dev/null | head -n 1)
[ -n "$extra" ] && fail "prod-web.txt includes $extra, which isn't a web server in prod. Both conditions must hold: join them with and."
missing=$(grep -vxF -f "$out" "$want" 2>/dev/null | head -n 1)
[ -n "$missing" ] && fail "prod-web.txt is missing $missing."
fail "prod-web.txt has the right names, but not once each in the order of inventory.json."
