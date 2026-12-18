set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace monitoring

ws=$LEARNER_HOME/lessons/monitoring
bin=$ws/bin
town=$ws/town

# Keep a wanderer that is already out walking (setup must be idempotent).
if pgrep -u "$LEARNER" -x wanderer >/dev/null; then
    exit 0
fi

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
# wanderer is a copy of sleep under another name, so ps and top show that name.
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/wanderer"

places=()
for area in harbour market library station; do
    for spot in attic cellar courtyard tower; do
        install -d -o "$LEARNER" -g "$LEARNER" "$town" "$town/$area" "$town/$area/$spot"
        places+=("$town/$area/$spot")
    done
done
target=${places[$(( RANDOM % ${#places[@]} ))]}

# Start wanderer as the learner, with its working directory set to the chosen place.
cd "$target"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/wanderer" infinity \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 30); do
    pgrep -u "$LEARNER" -x wanderer >/dev/null && exit 0
    sleep 0.1
done
echo "wanderer did not start" >&2
exit 1
