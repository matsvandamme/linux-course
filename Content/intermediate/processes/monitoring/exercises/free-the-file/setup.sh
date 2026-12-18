set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace monitoring

ws=$LEARNER_HOME/lessons/monitoring
bin=$ws/bin
report=$ws/report.csv
record=/var/lib/linuxcourse/processes-monitoring-holder

# Keep the current set of workers if the one holding the file is still alive (idempotent setup).
if [ -f "$record" ] && [ "$(cat "/proc/$(cat "$record")/comm" 2>/dev/null)" = worker ]; then
    exit 0
fi
pkill -KILL -u "$LEARNER" -f "$bin/worker" 2>/dev/null || true

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
# Three identical workers (copies of sleep). Only one of them inherits report.csv as file descriptor 3.
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/worker"
printf 'date,amount\n2026-01-05,120\n2026-01-06,80\n' > "$report"
chown "$LEARNER:$LEARNER" "$report"

cd "$ws"
holder_slot=$(( RANDOM % 3 ))
holder=
for slot in 0 1 2; do
    if [ "$slot" -eq "$holder_slot" ]; then
        setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
            env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/worker" infinity \
            </dev/null >/dev/null 2>&1 3>>"$report" &
        holder=$!
    else
        setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
            env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/worker" infinity \
            </dev/null >/dev/null 2>&1 &
    fi
done

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$holder" > "$record"
chmod 600 "$record"

for _ in $(seq 30); do
    [ "$(pgrep -c -u "$LEARNER" -x worker)" -ge 3 ] && exit 0
    sleep 0.1
done
echo "the workers did not start" >&2
exit 1
