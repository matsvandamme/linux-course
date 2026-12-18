set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace priorities-and-limits

ws=$LEARNER_HOME/lessons/priorities-and-limits
bin=$ws/bin

if pgrep -u "$LEARNER" -x indexer >/dev/null; then
    exit 0
fi

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/indexer"

# indexer starts with a tight open-files limit: soft 256, hard 4096.
cd "$ws"
setsid prlimit --nofile=256:4096 setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/indexer" infinity \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 30); do
    pgrep -u "$LEARNER" -x indexer >/dev/null && exit 0
    sleep 0.1
done
echo "indexer did not start" >&2
exit 1
