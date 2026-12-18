set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/vim-essentials/database.conf

[ -f "$file" ] || fail "database.conf is missing. Use Reset Lesson to get it back."
want='# Database settings for the shop
db_host = 10.0.0.5
db_name = shopdb
db_user = shop
backup_command = pg_dump shopdb > /backups/shopdb.sql
restore_hint = psql shopdb < /backups/shopdb.sql'
have=$(cat "$file")
[ "$have" = "$want" ] && pass "All five replaced with one :%s command. The g flag caught the second one on each backup line."

left=$(grep -o 'shopdb_old' "$file" | wc -l)
[ "$left" -eq 5 ] && fail "database.conf still contains shopdb_old five times. Use :%s, then save with :wq."
if [ "$left" -eq 2 ] && grep -q 'pg_dump shopdb >' "$file"; then
    fail "Two are left: the second one on each of the last two lines. Without the g flag, :s replaces only the first match on a line. Add g at the end."
fi
[ "$left" -gt 0 ] && fail "shopdb_old is still in the file $left time(s). Run :%s/shopdb_old/shopdb/g and save."
fail "No shopdb_old left, but the file doesn't match exactly. Check that each one became exactly shopdb and nothing else changed; u undoes."
