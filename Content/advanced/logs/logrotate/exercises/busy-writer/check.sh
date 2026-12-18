set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/logrotate/worker
conf=$LEARNER_HOME/lessons/logrotate/worker.conf
log=$dir/worker.log

[ -f "$conf" ] || fail "There's no ~/lessons/logrotate/worker.conf yet."
pid=$(pgrep -u learner -f "$dir/writer.sh" | head -n 1)
[ -n "$pid" ] || fail "The worker isn't running. Use Reset Lesson to start it again."
target=$(runuser -u learner -- readlink "/proc/$pid/fd/3" 2>/dev/null)
if [ "$target" != "$log" ]; then
    fail "The worker no longer writes to worker.log but to $(pretty_path "${target% (deleted)}"), probably after an earlier rotation that renamed its file. Use Reset Lesson to restart it, then try again."
fi
[ -f "$log" ] || fail "worker.log is missing. Use Reset Lesson to start over."

before=$(stat -c %i "$log")
state=$(runuser -u learner -- mktemp /tmp/logs-logrotate-state.XXXXXX)
trap 'rm -f "$state"' EXIT
runuser -u learner -- logrotate -f -s "$state" "$conf" >/dev/null 2>&1 \
    || fail "logrotate reports an error for worker.conf. Run logrotate -d -s ~/lessons/logrotate/state ~/lessons/logrotate/worker.conf to see it."
rotated=$(find "$dir" -maxdepth 1 -name 'worker.log?*' -newer "$dir/writer.sh" | head -n 1)
[ -n "$rotated" ] || fail "logrotate ran but didn't rotate worker.log. Does worker.conf name $log?"

sleep 1.2
[ -f "$log" ] || fail "After rotating, worker.log is gone and the worker writes into the renamed file. Use Reset Lesson, then try copytruncate."
if [ "$(stat -c %i "$log")" != "$before" ]; then
    fail "After rotating, worker.log is a new file, but the worker still writes into the old one, $(basename "$(runuser -u learner -- readlink "/proc/$pid/fd/3")"). Use Reset Lesson, then let logrotate copy and truncate instead."
fi
[ -s "$log" ] || fail "worker.log stayed empty after rotating. Is the worker still running?"
pass "The worker kept logging into worker.log: copytruncate copied the file and emptied it in place. Lines written between the copy and the truncate can be lost, which is the price."
