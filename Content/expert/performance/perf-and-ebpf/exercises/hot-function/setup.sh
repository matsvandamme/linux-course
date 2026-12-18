set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace perf-and-ebpf

ws=$LEARNER_HOME/lessons/perf-and-ebpf
bin=$ws/bin
record=/var/lib/linuxcourse/pf-perf-spin

# Keep the running program while it's alive (setup must be idempotent).
if [ -f "$record" ] && [ "$(cat "/proc/$(cut -d' ' -f1 "$record")/comm" 2>/dev/null)" = pf-spin ]; then
    exit 0
fi
pkill -KILL -u "$LEARNER" -x pf-spin 2>/dev/null || true

names=(parse_input hash_blocks sort_records render_page)
hot=$(( RANDOM % 4 ))
install -d -m 755 "$bin"
src=$(mktemp --suffix=.c)
cat > "$src" <<CSRC
/* pf-spin: four functions take turns; one of them does most of the work. */
#include <stdint.h>
#include <unistd.h>

static volatile uint64_t sink;

#define WORK(name, seed)                                                   \\
    __attribute__((noinline)) static void name(long n) {                   \\
        uint64_t x = seed;                                                 \\
        for (long i = 0; i < n; i++) x = x * 6364136223846793005ULL + 1442695040888963407ULL; \\
        sink = x;                                                          \\
    }

WORK(parse_input, 1)
WORK(hash_blocks, 2)
WORK(sort_records, 3)
WORK(render_page, 4)

#define N(i) ((i) == $hot ? 20000000L : 1000000L)

int main(void) {
    alarm(6 * 3600); /* never run forever if nobody resets the lesson */
    for (;;) {
        parse_input(N(0));
        hash_blocks(N(1));
        sort_records(N(2));
        render_page(N(3));
    }
}
CSRC
gcc -g -O1 -o "$bin/pf-spin" "$src"
rm -f "$src"
chmod 755 "$bin/pf-spin"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pf-spin" \
    </dev/null >/dev/null 2>&1 &
pid=$!
install -d -m 700 /var/lib/linuxcourse
printf '%s %s\n' "$pid" "${names[$hot]}" > "$record"
chmod 600 "$record"
for _ in $(seq 30); do
    [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = pf-spin ] && exit 0
    sleep 0.1
done
echo "pf-spin did not start" >&2
exit 1
