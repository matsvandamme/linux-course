set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/rsync-backups
d1=$ws/snapshots/day1
d2=$ws/snapshots/day2

[ -f "$d1/todo.txt" ] || fail "snapshots/day1 is damaged or missing. Use Reset Lesson to get it back."
[ "$(cat "$d1/todo.txt")" = "1. Write the backup script." ] || fail "snapshots/day1/todo.txt has changed, so the old snapshot no longer shows the past. Use Reset Lesson and try again."
[ -d "$d2" ] || fail "There's no snapshots/day2 yet."
[ -d "$d2/data" ] && fail "There's a data folder inside day2. Put a trailing slash on the source, data/, to copy its contents."
diff -rq "$ws/data" "$d2" >/dev/null 2>&1 || fail "snapshots/day2 isn't a complete copy of data yet. Compare them with diff -r."
for f in notes.txt photos/cat.txt; do
    if [ ! "$d1/$f" -ef "$d2/$f" ]; then
        fail "day2 is complete, but day2/$f is a separate copy instead of a hard link to day1/$f. Use --link-dest, and remember that a relative path there is relative to the destination folder."
    fi
done
links=$(stat -c %h "$d2/notes.txt")
pass "day2 is a full snapshot, but only todo.txt takes new space: notes.txt now has $links names, one in each snapshot."
