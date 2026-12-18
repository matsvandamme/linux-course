set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

pid=$(pgrep -o -u "$LEARNER" -x indexer)
[ -n "$pid" ] || fail "indexer isn't running. Use Reset Lesson to start it again; a restart would also lose any limit you set."
# /proc/<pid>/limits is readable by everyone: "Max open files  <soft>  <hard>  files".
read -r soft hard < <(awk '/^Max open files/ { print $4, $5 }' "/proc/$pid/limits")
[ "$hard" = 4096 ] || fail "indexer's hard limit is now $hard. Without privilege a hard limit can only go down, never back up, so use Reset Lesson and change only the soft limit."
[ "$soft" = 4096 ] && pass "indexer may now open 4096 files: you raised its soft limit to the hard limit while it kept running."
fail "indexer's soft limit for open files is $soft. Raise it to the hard limit, 4096."
