set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace seccomp
ws=/home/learner/lessons/seccomp/filter
record=/var/lib/linuxcourse/si-seccomp-task
install -d -m 755 /opt/si-seccomp
install -d -m 700 /var/lib/linuxcourse

# The trusted test harness. The check compiles the learner's filter.c against this copy.
cat > /opt/si-seccomp/main.c <<'C'
#define _GNU_SOURCE
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <sys/syscall.h>

void install_filter(void);

static const struct { const char *name; long nr; } probes[] = {
    { "getppid", SYS_getppid }, { "getuid", SYS_getuid }, { "getgid", SYS_getgid },
    { "geteuid", SYS_geteuid }, { "getegid", SYS_getegid }, { "sched_yield", SYS_sched_yield },
    { "getpid", SYS_getpid },
};

static int filter_count(void)
{
    char line[256];
    int n = -1;
    FILE *f = fopen("/proc/self/status", "r");
    if (!f) return -1;
    while (fgets(line, sizeof line, f))
        if (sscanf(line, "Seccomp_filters: %d", &n) == 1) break;
    fclose(f);
    return n;
}

int main(void)
{
    install_filter();
    printf("filters %d\n", filter_count());
    for (unsigned i = 0; i < sizeof probes / sizeof probes[0]; i++) {
        errno = 0;
        long r = syscall(probes[i].nr);
        printf("%s %d\n", probes[i].name, r < 0 ? errno : 0);
    }
    return 0;
}
C
install -d -o learner -g learner "$ws"
install -m 644 -o learner -g learner /opt/si-seccomp/main.c "$ws/main.c"

if [ -f "$record" ] && [ -f "$ws/filter.c" ]; then exit 0; fi

calls=(getppid getgid geteuid getegid sched_yield)
errs=(EPERM EACCES ENOSYS EIO ENOENT)
num=(1 13 38 5 2)
call=${calls[$(( RANDOM % 5 ))]}
i=$(( RANDOM % 5 ))
err=${errs[$i]}
printf '%s %s %s\n' "$call" "$err" "${num[$i]}" > "$record"
chmod 600 "$record"

cat > "$ws/TASK.txt" <<TXT
Make the system call  $call  fail with the error  $err  (errno ${num[$i]}).
Every other system call must keep working normally.
TXT

cat > "$ws/filter.c" <<C
/*
 * Task: see TASK.txt. Install a seccomp filter that makes ${call}() fail with ${err}
 * and lets every other system call through.
 *
 * Build and try it:   gcc -Wall -o sandbox main.c filter.c && ./sandbox
 * main.c calls install_filter() first and then tries a few system calls. It prints the
 * number of filters on the process and, per call, the errno it got (0 means success).
 */
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <errno.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#include <linux/audit.h>
#include <linux/filter.h>
#include <linux/seccomp.h>

#if defined(__aarch64__)
#define THIS_ARCH AUDIT_ARCH_AARCH64
#elif defined(__x86_64__)
#define THIS_ARCH AUDIT_ARCH_X86_64
#else
#error "unsupported architecture"
#endif

void install_filter(void)
{
    struct sock_filter filter[] = {
        /* Syscall numbers differ per architecture: kill the process on an unexpected one. */
        BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, arch)),
        BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, THIS_ARCH, 1, 0),
        BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS),

        /* Load the system call number into the accumulator. */
        BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),

        /* TODO: if the number is SYS_${call}, return SECCOMP_RET_ERRNO | ${err}. */

        /* Everything else is allowed. */
        BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
    };
    struct sock_fprog prog = {
        .len = sizeof filter / sizeof filter[0],
        .filter = filter,
    };

    /* Without this (or CAP_SYS_ADMIN) the kernel refuses the filter with EACCES. */
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) != 0) {
        perror("PR_SET_NO_NEW_PRIVS");
        exit(1);
    }
    if (prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &prog) != 0) {
        perror("PR_SET_SECCOMP");
        exit(1);
    }
}
C
chown learner:learner "$ws/TASK.txt" "$ws/filter.c"
