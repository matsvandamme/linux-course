set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace fork-and-exec

ws=$LEARNER_HOME/lessons/fork-and-exec
bin=$ws/bin
record=/var/lib/linuxcourse/pi-fork-and-exec-spawner

# Keep an existing spawner and its answer (setup must be idempotent).
if [ -f "$record" ] && [ -x "$bin/pi-spawner" ]; then
    exit 0
fi

children=$(shuf -i 3-6 -n 1)
failing=$(shuf -i 1-"$children" -n 1)
status=$(shuf -i 2-120 -n 1)

src=$(mktemp -d)
cat > "$src/spawner.c" <<EOF
#include <stdio.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

int main(void)
{
    struct timespec pause = { 0, 20 * 1000 * 1000 };
    for (int i = 1; i <= $children; i++) {
        pid_t pid = fork();
        if (pid == 0) {
            nanosleep(&pause, NULL);
            _exit(i == $failing ? $status : 0);
        }
    }
    while (wait(NULL) > 0)
        ;
    puts("pi-spawner: all workers finished.");
    return 0;
}
EOF
install -d -o "$LEARNER" -g "$LEARNER" "$bin"
gcc -O1 -o "$bin/pi-spawner" "$src/spawner.c"
strip "$bin/pi-spawner"
chown "$LEARNER:$LEARNER" "$bin/pi-spawner"
rm -rf "$src"

install -d -m 755 /var/lib/linuxcourse
printf 'children=%s\nstatus=%s\n' "$children" "$status" > "$record"
chmod 600 "$record"
