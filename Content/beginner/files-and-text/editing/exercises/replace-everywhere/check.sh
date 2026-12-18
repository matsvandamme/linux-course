set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/editing/deploy.conf

[ -f "$file" ] || fail "deploy.conf is missing. Use Reset Lesson to get it back."
want='# Deployment settings for the shop website
environment = production
web_server = web01.production.example.com
db_server = db01.production.example.com
db_name = shop_production
log_file = /var/log/shop/production.log
banner = This is the production site'
have=$(cat "$file")
[ "$have" = "$want" ] && pass "All six occurrences replaced in one go. Replacing by hand is how one gets missed."

left=$(grep -o 'staging' "$file" | wc -l)
[ "$left" -eq 6 ] && fail "deploy.conf still says staging six times. Use Control-\\ to replace, and save afterwards."
[ "$left" -gt 0 ] && fail "staging is still in the file $left time(s). Run the replace again and press A to replace all."
fail "No staging left, but the file doesn't match: check that every staging became exactly production and nothing else changed."
