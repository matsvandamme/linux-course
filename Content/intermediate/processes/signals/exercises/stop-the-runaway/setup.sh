set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace signals

ws=$LEARNER_HOME/lessons/signals
bin=$ws/bin
record=/var/lib/linuxcourse/processes-signals-runaway

# Keep the current crunchers if the runaway is still alive (setup must be idempotent).
if [ -f "$record" ] && [ "$(cat "/proc/$(cat "$record")/comm" 2>/dev/null)" = cruncher ]; then
    exit 0
fi
pkill -KILL -u "$LEARNER" -f "$bin/(cruncher|nap)" 2>/dev/null || true

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/nap"
cat > "$bin/cruncher" <<'SCRIPT'
#!/bin/bash
# A batch job. On SIGTERM it saves its work to the log, then exits cleanly.
log=$HOME/lessons/signals/cruncher.log
nap=
trap '[ -n "$nap" ] && kill "$nap" 2>/dev/null; echo "cruncher $$ saved its work and stopped" >> "$log"; exit 0' TERM
if [ "${CRUNCH:-}" = hard ]; then
    # The runaway: a loop that never rests. Capped at 20 minutes so a forgotten lesson
    # doesn't keep a CPU busy all day; Reset Lesson starts it again.
    end=$((SECONDS + 1200))
    while (( SECONDS < end )); do :; done
    echo "cruncher $$ ran out of time and gave up" >> "$log"
    exit 0
fi
while :; do
    "$(dirname "$0")/nap" 3600 & nap=$!
    wait "$nap"
done
SCRIPT
chown "$LEARNER:$LEARNER" "$bin/cruncher"
chmod 755 "$bin/cruncher"

# Three identical-looking crunchers; one of them, chosen at random, spins at 100% CPU.
cd "$ws"
runaway_slot=$(( RANDOM % 3 ))
runaway=
for slot in 0 1 2; do
    mode=idle
    [ "$slot" -eq "$runaway_slot" ] && mode=hard
    setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
        env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 CRUNCH="$mode" "$bin/cruncher" \
        </dev/null >/dev/null 2>&1 &
    [ "$mode" = hard ] && runaway=$!
done

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$runaway" > "$record"
chmod 600 "$record"

for _ in $(seq 30); do
    [ "$(pgrep -c -u "$LEARNER" -x cruncher)" -ge 3 ] && exit 0
    sleep 0.1
done
echo "the crunchers did not start" >&2
exit 1
