set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace signals

ws=$LEARNER_HOME/lessons/signals
bin=$ws/bin

if pgrep -u "$LEARNER" -x stubborn >/dev/null; then
    exit 0
fi

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/stubborn"

# Ignored signals stay ignored across exec, so stubborn (a copy of sleep) ignores HUP, INT and TERM.
cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 \
    bash -c 'trap "" HUP INT TERM; exec "$1/stubborn" infinity' _ "$bin" \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 30); do
    pgrep -u "$LEARNER" -x stubborn >/dev/null && exit 0
    sleep 0.1
done
echo "stubborn did not start" >&2
exit 1
