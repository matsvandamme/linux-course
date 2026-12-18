set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace scheduling

ws=$LEARNER_HOME/lessons/scheduling
bin=$ws/bin

# Keep a running process (setup must be idempotent).
if pgrep -u "$LEARNER" -x pi-roamer >/dev/null; then
    exit 0
fi

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
# A stand-in for a long-running worker: a copy of sleep under another name.
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/pi-roamer"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pi-roamer" infinity \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 50); do
    pgrep -u "$LEARNER" -x pi-roamer >/dev/null && exit 0
    sleep 0.1
done
echo "pi-roamer did not start" >&2
exit 1
