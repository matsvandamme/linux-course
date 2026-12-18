set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace method

ws=$LEARNER_HOME/lessons/method
bin=$ws/bin
record=/var/lib/linuxcourse/pf-method-roles

# Keep the current workers while all three are alive (setup must be idempotent).
if [ -f "$record" ]; then
    alive=0
    while read -r _ pid; do
        [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = pf-worker ] && alive=$((alive + 1))
    done < "$record"
    [ "$alive" -eq 3 ] && exit 0
fi
pkill -KILL -u "$LEARNER" -f "$bin/" 2>/dev/null || true
rm -f /var/lib/linuxcourse/pf-method-roles /var/lib/linuxcourse/pf-method-role-*

install -d -o "$LEARNER" -g "$LEARNER" "$bin"
src=$(mktemp --suffix=.c)
cat > "$src" <<'CSRC'
/* pf-worker: the role (cpu, io or idle) arrives on file descriptor 3. */
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv) {
    char role[16] = {0};
    if (read(3, role, sizeof role - 1) < 0) return 2;
    close(3);
    alarm(6 * 3600); /* never run forever if nobody resets the lesson */

    if (strncmp(role, "cpu", 3) == 0) {
        volatile unsigned long x = 1;
        for (;;) x = x * 6364136223846793005UL + 1442695040888963407UL;
    }
    if (strncmp(role, "io", 2) == 0) {
        const char *home = getenv("HOME");
        char path[256];
        static char block[65536];
        memset(block, 'x', sizeof block);
        snprintf(path, sizeof path, "%s/lessons/method/spool-%s.dat", home ? home : "/tmp", argc > 1 ? argv[1] : "0");
        int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        if (fd < 0) return 1;
        for (;;) {
            if (write(fd, block, sizeof block) < 0) return 1;
            fsync(fd);
            if (lseek(fd, 0, SEEK_CUR) >= 16 * 1024 * 1024) lseek(fd, 0, SEEK_SET);
            usleep(100000);
        }
    }
    for (;;) pause();
}
CSRC
gcc -O1 -o "$bin/pf-worker" "$src"
rm -f "$src"
chown "$LEARNER:$LEARNER" "$bin/pf-worker"

# Shuffle the three roles over slots 1-3. Each worker reads its role from an inherited
# descriptor that points at a root-only file, so the role isn't visible in its command line.
install -d -m 700 /var/lib/linuxcourse
roles=(cpu io idle)
for i in 2 1; do
    j=$(( RANDOM % (i + 1) ))
    tmp=${roles[$i]}; roles[$i]=${roles[$j]}; roles[$j]=$tmp
done
: > "$record"
cd "$ws"
for slot in 1 2 3; do
    role=${roles[$((slot - 1))]}
    printf '%s\n' "$role" > "/var/lib/linuxcourse/pf-method-role-$slot"
    chmod 600 "/var/lib/linuxcourse/pf-method-role-$slot"
    setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
        env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pf-worker" "$slot" \
        </dev/null >/dev/null 2>&1 3<"/var/lib/linuxcourse/pf-method-role-$slot" &
    printf '%s %s\n' "$role" "$!" >> "$record"
done
chmod 600 "$record"

for _ in $(seq 30); do
    [ "$(pgrep -c -u "$LEARNER" -x pf-worker)" -ge 3 ] && exit 0
    sleep 0.1
done
echo "the workers did not start" >&2
exit 1
