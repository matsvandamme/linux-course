set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace signals

ws=$LEARNER_HOME/lessons/signals
bin=$ws/bin
record=/var/lib/linuxcourse/processes-signals-greeter

if [ -f "$record" ] && [ "$(cat "/proc/$(cat "$record")/comm" 2>/dev/null)" = greeter ]; then
    exit 0
fi
pkill -KILL -u "$LEARNER" -f "$bin/greeter" 2>/dev/null || true

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/nap"
cat > "$bin/greeter" <<'SCRIPT'
#!/bin/bash
# A tiny daemon. It reads greeter.conf when it starts, and again whenever it receives SIGHUP.
conf=$HOME/lessons/signals/greeter.conf
log=$HOME/lessons/signals/greeter.log
load() {
    greeting=$(sed -n 's/^greeting=//p' "$conf")
    echo "pid $$ loaded greeting: $greeting" >> "$log"
}
trap load HUP
trap '[ -n "${nap:-}" ] && kill "$nap" 2>/dev/null; exit 0' TERM
load
while :; do
    "$(dirname "$0")/nap" 3600 & nap=$!
    wait "$nap"
    kill "$nap" 2>/dev/null
done
SCRIPT
chown "$LEARNER:$LEARNER" "$bin/greeter"
chmod 755 "$bin/greeter"

printf '# Settings for greeter. Send it SIGHUP after editing.\ngreeting=Good morning\n' > "$ws/greeter.conf"
chown "$LEARNER:$LEARNER" "$ws/greeter.conf"
rm -f "$ws/greeter.log"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/greeter" \
    </dev/null >/dev/null 2>&1 &
pid=$!

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$pid" > "$record"
chmod 600 "$record"

for _ in $(seq 30); do
    grep -q "^pid $pid loaded" "$ws/greeter.log" 2>/dev/null && exit 0
    sleep 0.1
done
echo "greeter did not start" >&2
exit 1
