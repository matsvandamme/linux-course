set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace perf-and-ebpf

ws=$LEARNER_HOME/lessons/perf-and-ebpf
record=/var/lib/linuxcourse/pf-perf-run

# Keep the current sources and run id (setup must be idempotent).
if [ -f "$record" ] && [ -f "$ws/probe.c" ] && [ -f "$ws/perf-open.c" ]; then
    exit 0
fi

run=$(head -c 3 /dev/urandom | od -An -tx1 | tr -d ' \n')
cat > "$ws/perf-open.c" <<'CSRC'
/* Ask the kernel for a perf event: a software counter for this process, user space only. */
#include <errno.h>
#include <linux/perf_event.h>
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

int main(void) {
    struct perf_event_attr attr;
    memset(&attr, 0, sizeof attr);
    attr.type = PERF_TYPE_SOFTWARE;
    attr.size = sizeof attr;
    attr.config = PERF_COUNT_SW_TASK_CLOCK;
    attr.exclude_kernel = 1;
    attr.exclude_hv = 1;
    long fd = syscall(SYS_perf_event_open, &attr, 0, -1, -1, 0);
    if (fd < 0) {
        printf("perf_event_open failed: %s (errno %d)\n", strerror(errno), errno);
        return 1;
    }
    printf("perf_event_open worked: fd %ld\n", fd);
    return 0;
}
CSRC
cat > "$ws/probe.c" <<CSRC
/* Try six system calls and report which ones the kernel (or a filter in front of it) lets through. */
#include <errno.h>
#include <linux/bpf.h>
#include <linux/keyctl.h>
#include <linux/perf_event.h>
#include <stdio.h>
#include <string.h>
#include <sys/syscall.h>
#include <unistd.h>

#define RUN_ID "$run"

static void report(const char *name, long result) {
    if (result >= 0) printf("%-16s allowed\\n", name);
    else printf("%-16s blocked (%s)\\n", name, strerror(errno));
}

int main(void) {
    printf("run: %s\\n", RUN_ID);

    struct perf_event_attr pe;
    memset(&pe, 0, sizeof pe);
    pe.type = PERF_TYPE_SOFTWARE; pe.size = sizeof pe; pe.config = PERF_COUNT_SW_TASK_CLOCK;
    pe.exclude_kernel = 1; pe.exclude_hv = 1;
    report("perf_event_open", syscall(SYS_perf_event_open, &pe, 0, -1, -1, 0));

    union bpf_attr bp;
    memset(&bp, 0, sizeof bp);
    bp.map_type = BPF_MAP_TYPE_ARRAY; bp.key_size = 4; bp.value_size = 8; bp.max_entries = 1;
    report("bpf", syscall(SYS_bpf, BPF_MAP_CREATE, &bp, sizeof bp));

    long uring_params[32] = {0};
    report("io_uring_setup", syscall(SYS_io_uring_setup, 4, uring_params));
    report("keyctl", syscall(SYS_keyctl, KEYCTL_GET_KEYRING_ID, KEY_SPEC_SESSION_KEYRING, 0));

    char buf[8];
    report("getrandom", syscall(SYS_getrandom, buf, sizeof buf, 0));
    report("epoll_create1", syscall(SYS_epoll_create1, 0));
    return 0;
}
CSRC
chown "$LEARNER:$LEARNER" "$ws/probe.c" "$ws/perf-open.c"
install -d -m 700 /var/lib/linuxcourse
cp "$ws/probe.c" /var/lib/linuxcourse/pf-perf-probe.c
printf '%s\n' "$run" > "$record"
chmod 600 "$record" /var/lib/linuxcourse/pf-perf-probe.c
