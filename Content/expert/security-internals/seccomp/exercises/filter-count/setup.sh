set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace seccomp
ws=/home/learner/lessons/seccomp
install -d -m 755 /opt/si-seccomp
install -d -m 700 /var/lib/linuxcourse

# The demo program used in the lesson text.
install -d -o learner -g learner "$ws/demo"
cat > "$ws/demo/blocked.c" <<'C'
#define _GNU_SOURCE
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <sched.h>
#include <sys/mount.h>
#include <sys/personality.h>
#include <sys/syscall.h>
#include <linux/keyctl.h>

static void try(const char *name, long r)
{
    if (r < 0)
        printf("%-12s fails: %s\n", name, strerror(errno));
    else
        printf("%-12s works\n", name);
}

int main(void)
{
    try("getppid", syscall(SYS_getppid));
    try("keyctl", syscall(SYS_keyctl, KEYCTL_GET_KEYRING_ID, KEY_SPEC_SESSION_KEYRING, 0));
    try("personality", personality(ADDR_NO_RANDOMIZE));
    try("unshare", unshare(CLONE_NEWUTS));
    try("mount", mount("none", "/mnt", "tmpfs", 0, NULL));
    return 0;
}
C
chown learner:learner "$ws/demo/blocked.c"

if pgrep -x si-jailed >/dev/null; then exit 0; fi

# si-jailed installs N extra allow-everything filters (after setting no_new_privs) and then waits.
cat > /opt/si-seccomp/si-jailed.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/prctl.h>
#include <linux/filter.h>
#include <linux/seccomp.h>

int main(int argc, char **argv)
{
    int n = argc > 1 ? atoi(argv[1]) : 0;
    struct sock_filter allow[] = { BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW) };
    struct sock_fprog prog = { .len = 1, .filter = allow };
    if (n > 0 && prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) != 0) return 1;
    for (int i = 0; i < n; i++)
        if (prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &prog) != 0) return 1;
    for (;;) pause();
}
C
gcc -O1 -o /opt/si-seccomp/si-jailed /opt/si-seccomp/si-jailed.c

n=$(( RANDOM % 4 ))
flag=()
if [ "$n" -eq 0 ] && [ $(( RANDOM % 2 )) -eq 0 ]; then flag=(--no-new-privs); fi
setsid setpriv --reuid=learner --regid=learner --clear-groups "${flag[@]}" \
    /opt/si-seccomp/si-jailed "$n" </dev/null >/dev/null 2>&1 &
for _ in $(seq 1 30); do pgrep -x si-jailed >/dev/null && break; sleep 0.1; done
pgrep -x si-jailed >/dev/null
