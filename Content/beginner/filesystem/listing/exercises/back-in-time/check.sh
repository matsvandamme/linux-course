set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/listing/report.txt

[ -f "$file" ] || fail "report.txt is missing from ~/lessons/listing. Use Reset Lesson to bring it back."
mtime=$(date -d "@$(stat -c %Y "$file")" '+%Y-%m-%d %H:%M')
day=${mtime% *}
[ "$mtime" = "2000-01-01 12:00" ] && pass "report.txt now claims to date from noon on 1 January 2000. Its ctime, though, still knows when you changed it: try stat."
[ "$day" = "2000-01-01" ] && fail "The day is right, but the time is ${mtime#* }. Include the time of day: 12:00."
fail "report.txt's modification time is $mtime. Set it to 1 January 2000, 12:00."
