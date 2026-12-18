set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace virtual-memory

ws=$LEARNER_HOME/lessons/virtual-memory
bin=$ws/bin
record=/var/lib/linuxcourse/pi-virtual-memory-reserve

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

# Keep a running reservation (setup must be idempotent).
if pgrep -u "$LEARNER" -x pi-reserve >/dev/null && [ -f "$record" ]; then
    exit 0
fi

reserved=$(shuf -i 300-900 -n 1)
touched=$(shuf -i 20-90 -n 1)
src=$(mktemp -d)
cat > "$src/reserve.c" <<SRC
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

int main(void)
{
    size_t reserved = (size_t)$reserved << 20, touched = (size_t)$touched << 20;
    char *p = mmap(NULL, reserved, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (p == MAP_FAILED)
        return 1;
    madvise(p, reserved, MADV_NOHUGEPAGE);   /* 4 KiB pages only, so RSS is exact */
    memset(p, 1, touched);                   /* use only the beginning */
    for (;;)
        pause();
}
SRC
install -d -o "$LEARNER" -g "$LEARNER" "$bin"
gcc -O1 -o "$bin/pi-reserve" "$src/reserve.c"
strip "$bin/pi-reserve"
chown "$LEARNER:$LEARNER" "$bin/pi-reserve"
rm -rf "$src"

cd "$ws"
setsid setpriv --reuid="$LEARNER" --regid="$LEARNER" --init-groups \
    env -i HOME="$LEARNER_HOME" PATH=/usr/bin:/bin LANG=C.UTF-8 "$bin/pi-reserve" \
    </dev/null >/dev/null 2>&1 &

for _ in $(seq 50); do
    if pgrep -u "$LEARNER" -x pi-reserve >/dev/null; then
        install -d -m 755 /var/lib/linuxcourse
        printf 'reserved=%s\ntouched=%s\n' "$reserved" "$touched" > "$record"
        chmod 600 "$record"
        exit 0
    fi
    sleep 0.1
done
echo "pi-reserve did not start" >&2
exit 1
