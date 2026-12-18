set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace what-is-a-process

ws=$LEARNER_HOME/lessons/what-is-a-process
bin=$ws/bin

# Keep a running tree (setup must be idempotent); otherwise clear leftovers and build a new one.
if pgrep -u "$LEARNER" -x courier >/dev/null; then
    exit 0
fi
pkill -KILL -u "$LEARNER" -f "$bin/(north-station|south-station|courier|porter|clerk)" 2>/dev/null || true

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
# The helpers are copies of sleep under other names, so ps and pstree show those names.
for name in courier porter clerk; do
    install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/$name"
done

# courier ends up under one of the two stations, chosen at random.
if [ $(( RANDOM % 2 )) -eq 0 ]; then north="courier porter"; south="clerk porter"
else north="clerk porter"; south="courier porter"; fi

write_station() {
    local file=$bin/$1 helpers=$2 helper
    {
        echo '#!/bin/bash'
        echo '# A parent process: it starts its helpers, then waits for them.'
        for helper in $helpers; do
            echo "$bin/$helper infinity &"
        done
        echo 'wait'
    } > "$file"
    chown "$LEARNER:$LEARNER" "$file"
    chmod 755 "$file"
}
write_station north-station "$north"
write_station south-station "$south"

# Start both stations as the learner, in their own sessions, so they outlive this script.
cd "$ws"
for station in north-station south-station; do
    setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
        env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/$station" \
        </dev/null >/dev/null 2>&1 &
done

for _ in $(seq 30); do
    pgrep -u "$LEARNER" -x courier >/dev/null && exit 0
    sleep 0.1
done
echo "courier did not start" >&2
exit 1
