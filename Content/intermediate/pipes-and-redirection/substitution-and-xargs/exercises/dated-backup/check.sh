set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/substitution-and-xargs
today=$(date +%F)
yesterday=$(date -d yesterday +%F)

for d in "$today" "$yesterday"; do
    [ -d "$ws/backup-$d" ] && pass "backup-$d exists: the shell ran date and pasted its output into the name."
done
[ -e "$ws/backup-$today" ] && fail "backup-$today exists but isn't a directory."
[ -d "$ws/backup-" ] && fail "There's a folder called just \"backup-\": the substitution produced nothing. Check the date command on its own first."
other=$(find "$ws" -maxdepth 1 -name 'backup*' -printf '%f\n' 2>/dev/null | awk 'NR == 1')
[ -n "$other" ] && fail "Found \"$other\", but today's name is backup-$today. Use date +%F inside \$( )."
fail "There's no backup-YYYY-MM-DD folder in ~/lessons/substitution-and-xargs yet."
