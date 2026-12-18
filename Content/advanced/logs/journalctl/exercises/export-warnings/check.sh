set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
export_file=$LEARNER_HOME/lessons/journalctl/backup-warnings.json
unit=logs-backup.service

[ -f "$export_file" ] || fail "There's no ~/lessons/journalctl/backup-warnings.json yet."
[ -s "$export_file" ] || fail "backup-warnings.json is empty. Did journalctl print an error instead? Remember sudo."
mine=$(jq -r '.__CURSOR // empty' "$export_file" 2>/dev/null) || fail "backup-warnings.json isn't JSON. Use -o json."
[ -n "$mine" ] || fail "backup-warnings.json is JSON, but it has no journal entries in it. Export with journalctl ... -o json."

all=$(journalctl -u "$unit" -p warning -o json 2>/dev/null | jq -r '.__CURSOR')
boot=$(journalctl -b -u "$unit" -p warning -o json 2>/dev/null | jq -r '.__CURSOR')
[ -n "$boot" ] || fail "The backup service hasn't logged anything in this boot. Use Reset Lesson to run it again."

extra=$(comm -23 <(sort -u <<<"$mine") <(sort -u <<<"$all") | wc -l)
if [ "$extra" -gt 0 ]; then
    low=$(jq -r 'select((.PRIORITY // "9" | tonumber) > 4) | .__CURSOR' "$export_file" | wc -l)
    [ "$low" -gt 0 ] && fail "The export has $low entries less severe than warning. Add a priority filter."
    fail "The export has $extra entries that don't belong to $unit. Filter by unit."
fi
missing=$(comm -13 <(sort -u <<<"$mine") <(sort -u <<<"$boot") | wc -l)
[ "$missing" -gt 0 ] && fail "The export is missing $missing of the unit's warning-or-worse entries. Export again, without -n or other limits."
count=$(sort -u <<<"$mine" | wc -l)
pass "All $count entries match the journal, including systemd's own messages about the unit. Try jq -r .MESSAGE on the file."
