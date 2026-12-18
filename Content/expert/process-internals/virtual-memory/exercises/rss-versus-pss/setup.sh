set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace virtual-memory

ws=$LEARNER_HOME/lessons/virtual-memory
bin=$ws/bin

# The lesson's demo program (lazy allocation). Keep the learner's edits if it already exists.
if [ ! -e "$ws/lazy.c" ]; then
    cat > "$ws/lazy.c" <<'DEMO'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/* Returns one field of /proc/self/status, such as "VmRSS", in kB. */
static long status_kb(const char *field)
{
    char line[256];
    long kb = -1;
    FILE *f = fopen("/proc/self/status", "r");
    while (f && fgets(line, sizeof line, f))
        if (strncmp(line, field, strlen(field)) == 0 && line[strlen(field)] == ':')
            kb = atol(line + strlen(field) + 1);
    if (f)
        fclose(f);
    return kb;
}

static void report(const char *when, long size0, long rss0)
{
    printf("%-22s VmSize %+5ld MiB   VmRSS %+5ld MiB\n", when,
           (status_kb("VmSize") - size0 + 512) / 1024,
           (status_kb("VmRSS") - rss0 + 512) / 1024);
}

int main(void)
{
    const size_t size = 256UL << 20;            /* 256 MiB */
    long size0 = status_kb("VmSize"), rss0 = status_kb("VmRSS");

    char *p = malloc(size);
    if (p == NULL) {
        perror("malloc");
        return 1;
    }
    report("after malloc:", size0, rss0);

    long page = sysconf(_SC_PAGESIZE);
    for (size_t i = 0; i < size; i += page)    /* write one byte in every page */
        p[i] = 1;
    report("after touching it:", size0, rss0);

    free(p);
    report("after free:", size0, rss0);
    return 0;
}
DEMO
    chown "$LEARNER:$LEARNER" "$ws/lazy.c"
fi

# Keep the running pair (setup must be idempotent).
if pgrep -u "$LEARNER" -x pi-sharer >/dev/null; then
    exit 0
fi

shared=$(shuf -i 64-160 -n 1)
private=$(shuf -i 16-48 -n 1)
src=$(mktemp -d)
cat > "$src/sharer.c" <<SRC
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <unistd.h>

int main(void)
{
    size_t shared = (size_t)$shared << 20, private = (size_t)$private << 20;
    char *s = mmap(NULL, shared, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
    if (s == MAP_FAILED)
        return 1;
    memset(s, 1, shared);                    /* both processes will map these pages */
    if (fork() == 0) {
        prctl(PR_SET_NAME, "pi-twin");
        volatile char sum = 0;               /* read every page so the child maps it too */
        for (size_t i = 0; i < shared; i += 4096)
            sum += s[i];
        for (;;)
            pause();
    }
    char *p = mmap(NULL, private, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (p == MAP_FAILED)
        return 1;
    memset(p, 1, private);                   /* only the parent maps these */
    for (;;)
        pause();
}
SRC
install -d -o "$LEARNER" -g "$LEARNER" "$bin"
gcc -O1 -o "$bin/pi-sharer" "$src/sharer.c"
strip "$bin/pi-sharer"
chown "$LEARNER:$LEARNER" "$bin/pi-sharer"
rm -rf "$src"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pi-sharer" \
    </dev/null >/dev/null 2>&1 &

# Wait until both processes run and the child has mapped the shared pages.
for _ in $(seq 100); do
    parent=$(pgrep -o -u "$LEARNER" -x pi-sharer || true)
    if [ -n "$parent" ] && pgrep -u "$LEARNER" -x pi-twin >/dev/null; then
        pss=$(runuser -u "$LEARNER" -- awk '/^Pss:/ { print $2 }' "/proc/$parent/smaps_rollup" 2>/dev/null || true)
        rss=$(runuser -u "$LEARNER" -- awk '/^Rss:/ { print $2 }' "/proc/$parent/smaps_rollup" 2>/dev/null || true)
        if [ -n "$pss" ] && [ -n "$rss" ] && [ $((rss - pss)) -gt $((shared * 1024 / 3)) ]; then
            exit 0
        fi
    fi
    sleep 0.1
done
echo "pi-sharer did not settle" >&2
exit 1
