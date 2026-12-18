set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace signals-in-depth

ws=$LEARNER_HOME/lessons/signals-in-depth
bin=$ws/bin

# Keep a running listener (setup must be idempotent).
if pgrep -u "$LEARNER" -x pi-listener >/dev/null; then
    exit 0
fi

# Pick 3-5 signals to catch, 2 to ignore and 2 to block, at random, so every learner decodes
# a different mask.
mapfile -t pool < <(for s in HUP INT QUIT USR1 USR2 PIPE ALRM TERM CHLD CONT TSTP TTIN TTOU URG WINCH; do kill -l "$s"; done | shuf)
n=$(shuf -i 3-5 -n 1)
list() { local IFS=,; echo "$*"; }
caught=$(list "${pool[@]:0:n}")
ignored=$(list "${pool[@]:n:2}")
blocked=$(list "${pool[@]:n+2:2}")

src=$(mktemp -d)
cat > "$src/listener.c" <<EOF
#include <signal.h>
#include <unistd.h>

static void on_signal(int sig) { (void)sig; }

int main(void)
{
    int caught[] = { $caught }, ignored[] = { $ignored }, blocked[] = { $blocked };
    struct sigaction sa = { 0 };
    sigset_t set;

    for (int s = 1; s < 32; s++)          /* start from a clean slate */
        if (s != SIGKILL && s != SIGSTOP)
            signal(s, SIG_DFL);
    sa.sa_handler = on_signal;
    sigemptyset(&sa.sa_mask);
    for (unsigned i = 0; i < sizeof caught / sizeof *caught; i++)
        sigaction(caught[i], &sa, NULL);
    for (unsigned i = 0; i < sizeof ignored / sizeof *ignored; i++)
        signal(ignored[i], SIG_IGN);
    sigemptyset(&set);
    for (unsigned i = 0; i < sizeof blocked / sizeof *blocked; i++)
        sigaddset(&set, blocked[i]);
    sigprocmask(SIG_BLOCK, &set, NULL);
    for (;;)
        pause();
}
EOF
install -d -o "$LEARNER" -g "$LEARNER" "$bin"
gcc -O1 -o "$bin/pi-listener" "$src/listener.c"
strip "$bin/pi-listener"
chown "$LEARNER:$LEARNER" "$bin/pi-listener"
rm -rf "$src"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pi-listener" \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 50); do
    pgrep -u "$LEARNER" -x pi-listener >/dev/null && exit 0
    sleep 0.1
done
echo "pi-listener did not start" >&2
exit 1
