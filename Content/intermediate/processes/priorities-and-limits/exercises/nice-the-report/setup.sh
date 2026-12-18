set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace priorities-and-limits

ws=$LEARNER_HOME/lessons/priorities-and-limits
bin=$ws/bin

if pgrep -u "$LEARNER" -x nightly-report >/dev/null; then
    exit 0
fi

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
# A stand-in for a long batch job: a copy of sleep under another name.
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/nightly-report"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/nightly-report" infinity \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 30); do
    pgrep -u "$LEARNER" -x nightly-report >/dev/null && exit 0
    sleep 0.1
done
echo "nightly-report did not start" >&2
exit 1
