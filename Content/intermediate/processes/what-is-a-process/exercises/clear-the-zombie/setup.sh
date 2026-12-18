set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace what-is-a-process

ws=$LEARNER_HOME/lessons/what-is-a-process
bin=$ws/bin

# Keep an existing lazy parent (setup must be idempotent).
if pgrep -u "$LEARNER" -x lazy-parent >/dev/null; then
    exit 0
fi

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
for name in lazy-parent ghost; do
    install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/$name"
done

# bash starts ghost, then replaces itself with lazy-parent (a sleep), which never calls wait().
# When ghost exits half a second later, nobody collects its exit status: it becomes a zombie.
cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 \
    bash -c '"$1/ghost" 0.5 & exec "$1/lazy-parent" infinity' _ "$bin" \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 50); do
    if ps -u "$LEARNER" -o stat=,comm= | awk '$1 ~ /^Z/ && $2 == "ghost" { found = 1 } END { exit !found }'; then
        exit 0
    fi
    sleep 0.1
done
echo "the zombie did not appear" >&2
exit 1
