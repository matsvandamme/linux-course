set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace signals-in-depth

ws=$LEARNER_HOME/lessons/signals-in-depth
bin=$ws/bin
record=/var/lib/linuxcourse/pi-signals-keeper

# Keep a running keeper (setup must be idempotent).
if pgrep -u "$LEARNER" -x pi-keeper >/dev/null && [ -f "$record" ]; then
    exit 0
fi

workers=$(shuf -i 3-5 -n 1)
src=$(mktemp -d)
cat > "$src/keeper.c" <<EOF
#include <signal.h>
#include <sys/prctl.h>
#include <sys/wait.h>
#include <unistd.h>

/* The bug: one waitpid() per SIGCHLD. Standard signals don't queue, so when several
   children end while SIGCHLD is blocked, the handler runs once and reaps only one. */
static void on_child(int sig)
{
    (void)sig;
    waitpid(-1, NULL, WNOHANG);
}

int main(void)
{
    struct sigaction sa = { 0 };
    sigset_t chld;

    sa.sa_handler = on_child;
    sigemptyset(&sa.sa_mask);
    sa.sa_flags = SA_RESTART;
    sigaction(SIGCHLD, &sa, NULL);

    sigemptyset(&chld);
    sigaddset(&chld, SIGCHLD);
    sigprocmask(SIG_BLOCK, &chld, NULL);      /* "busy": hold SIGCHLD for a moment */
    for (int i = 0; i < $workers; i++)
        if (fork() == 0) {
            prctl(PR_SET_NAME, "pi-worker");
            _exit(0);
        }
    sleep(1);
    sigprocmask(SIG_UNBLOCK, &chld, NULL);    /* one pending SIGCHLD is delivered */
    for (;;)
        pause();
}
EOF
install -d -o "$LEARNER" -g "$LEARNER" "$bin"
gcc -O1 -o "$bin/pi-keeper" "$src/keeper.c"
chown "$LEARNER:$LEARNER" "$bin/pi-keeper"
rm -rf "$src"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pi-keeper" \
    </dev/null >/dev/null 2>&1 &

zombies() { ps -u "$LEARNER" -o stat=,comm= | awk '$1 ~ /^Z/ && $2 == "pi-worker" { n++ } END { print n + 0 }'; }
for _ in $(seq 50); do
    pid=$(pgrep -o -u "$LEARNER" -x pi-keeper || true)
    if [ -n "$pid" ] && [ "$(zombies)" -eq $((workers - 1)) ]; then
        install -d -m 755 /var/lib/linuxcourse
        echo "$pid" > "$record"
        chmod 600 "$record"
        exit 0
    fi
    sleep 0.1
done
echo "pi-keeper's zombies did not appear" >&2
exit 1
