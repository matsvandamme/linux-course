set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace scheduling

ws=$LEARNER_HOME/lessons/scheduling
bin=$ws/bin
record=/var/lib/linuxcourse/pi-scheduling-policy

# Keep a running job and its assignment (setup must be idempotent).
if pgrep -u "$LEARNER" -x pi-nightjob >/dev/null && [ -f "$record" ]; then
    exit 0
fi

# Each learner gets one of the two unprivileged low-priority policies, at random.
policy=$(shuf -e SCHED_BATCH SCHED_IDLE -n 1)
install -d -m 755 /var/lib/linuxcourse
echo "$policy" > "$record"
chmod 600 "$record"
printf 'Put pi-nightjob under %s.\n' "$policy" > "$ws/assignment.txt"
chown "$LEARNER:$LEARNER" "$ws/assignment.txt"

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
install -o "$LEARNER" -g "$LEARNER" -m 755 /usr/bin/sleep "$bin/pi-nightjob"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pi-nightjob" infinity \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 50); do
    pgrep -u "$LEARNER" -x pi-nightjob >/dev/null && exit 0
    sleep 0.1
done
echo "pi-nightjob did not start" >&2
exit 1
