set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace cpu-and-memory

ws=$LEARNER_HOME/lessons/cpu-and-memory
bin=$ws/bin
record=/var/lib/linuxcourse/pf-cpumem-roles

# Keep the current tickers while all three are alive (setup must be idempotent).
if [ -f "$record" ]; then
    alive=0
    while read -r _ pid; do
        [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = pf-ticker ] && alive=$((alive + 1))
    done < "$record"
    [ "$alive" -eq 3 ] && exit 0
fi
pkill -KILL -u "$LEARNER" -f "$bin/" 2>/dev/null || true
rm -f /var/lib/linuxcourse/pf-cpumem-roles /var/lib/linuxcourse/pf-cpumem-role-*

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
src=$(mktemp --suffix=.c)
cat > "$src" <<'CSRC'
/* pf-ticker: wakes up again and again; how often depends on its role (fast, medium, slow), read from fd 3. */
#include <string.h>
#include <unistd.h>

int main(void) {
    char role[16] = {0};
    if (read(3, role, sizeof role - 1) < 0) return 2;
    close(3);
    alarm(6 * 3600); /* never run forever if nobody resets the lesson */
    useconds_t pause_us = 500000;
    if (strncmp(role, "fast", 4) == 0) pause_us = 1000;
    else if (strncmp(role, "medium", 6) == 0) pause_us = 20000;
    for (;;) usleep(pause_us);
}
CSRC
gcc -O1 -o "$bin/pf-ticker" "$src"
rm -f "$src"
chown "$LEARNER:$LEARNER" "$bin/pf-ticker"

install -d -m 700 /var/lib/linuxcourse
roles=(fast medium slow)
for i in 2 1; do
    j=$(( RANDOM % (i + 1) ))
    tmp=${roles[$i]}; roles[$i]=${roles[$j]}; roles[$j]=$tmp
done
: > "$record"
cd "$ws"
for slot in 1 2 3; do
    role=${roles[$((slot - 1))]}
    printf '%s\n' "$role" > "/var/lib/linuxcourse/pf-cpumem-role-$slot"
    chmod 600 "/var/lib/linuxcourse/pf-cpumem-role-$slot"
    setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
        env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pf-ticker" "$slot" \
        </dev/null >/dev/null 2>&1 3<"/var/lib/linuxcourse/pf-cpumem-role-$slot" &
    printf '%s %s\n' "$role" "$!" >> "$record"
done
chmod 600 "$record"

for _ in $(seq 30); do
    [ "$(pgrep -c -u "$LEARNER" -x pf-ticker)" -ge 3 ] && exit 0
    sleep 0.1
done
echo "the tickers did not start" >&2
exit 1
