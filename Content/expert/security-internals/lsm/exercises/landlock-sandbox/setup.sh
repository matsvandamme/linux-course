set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace lsm
ws=/home/learner/lessons/lsm/landlock
install -d -m 755 /opt/si-lsm

# The trusted test harness. The check compiles the learner's restrict.c against this copy.
cat > /opt/si-lsm/main.c <<'C'
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <sys/stat.h>

void restrict_writes_to(const char *dir);

static void report(const char *what, int r)
{
    printf("%s %d\n", what, r < 0 ? errno : 0);
}

int main(int argc, char **argv)
{
    char p[512];
    int fd;

    if (argc != 3) {
        fprintf(stderr, "usage: %s ALLOWED_DIR OTHER_DIR\n", argv[0]);
        return 2;
    }
    restrict_writes_to(argv[1]);

    fd = open("/etc/hostname", O_RDONLY);
    report("read-etc", fd);
    if (fd >= 0) close(fd);

    snprintf(p, sizeof p, "%s/new.txt", argv[1]);
    fd = open(p, O_WRONLY | O_CREAT, 0644);
    report("create-inside", fd);
    if (fd >= 0) close(fd);

    snprintf(p, sizeof p, "%s/new.txt", argv[2]);
    fd = open(p, O_WRONLY | O_CREAT, 0644);
    report("create-outside", fd);
    if (fd >= 0) close(fd);

    snprintf(p, sizeof p, "%s/old.txt", argv[2]);
    fd = open(p, O_WRONLY);
    report("write-existing-outside", fd);
    if (fd >= 0) close(fd);
    report("unlink-outside", unlink(p));

    snprintf(p, sizeof p, "%s/sub", argv[2]);
    report("mkdir-outside", mkdir(p, 0755));
    return 0;
}
C

install -d -o learner -g learner "$ws" "$ws/in" "$ws/out"
install -m 644 -o learner -g learner /opt/si-lsm/main.c "$ws/main.c"
[ -f "$ws/out/old.txt" ] || install -m 644 -o learner -g learner /dev/null "$ws/out/old.txt"
if [ -f "$ws/restrict.c" ]; then exit 0; fi

cat > "$ws/restrict.c" <<'C'
/*
 * Sandbox the calling process with Landlock: afterwards it may create, write to and delete
 * files only below `dir`. Reading is not restricted. Everything else that would change the
 * file system outside `dir` must fail with EACCES.
 *
 * Build:  gcc -Wall -o sandbox main.c restrict.c
 * Run:    ./sandbox "$PWD/in" "$PWD/out"
 *
 * main.c restricts itself with restrict_writes_to(), then tries to read /etc/hostname, to create
 * a file inside the first directory and a file, an overwrite, an unlink and a mkdir in the second.
 * It prints each attempt with its errno (0 means it worked).
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#include <linux/landlock.h>

void restrict_writes_to(const char *dir)
{
    /*
     * TODO 1: the access rights this ruleset *handles*. Handled rights are denied unless a rule
     * allows them; rights that aren't handled stay unrestricted. Combine LANDLOCK_ACCESS_FS_*
     * constants with |: WRITE_FILE, REMOVE_DIR, REMOVE_FILE, MAKE_REG, MAKE_DIR, MAKE_SYM, ...
     * See /usr/include/linux/landlock.h or man 7 landlock.
     */
    uint64_t handled = 0;

    /* TODO 2: the rights the rule grants back beneath `dir`. */
    uint64_t allowed = 0;

    struct landlock_ruleset_attr attr = { .handled_access_fs = handled };
    int ruleset = syscall(SYS_landlock_create_ruleset, &attr, sizeof attr, 0);
    if (ruleset < 0) {
        perror("landlock_create_ruleset");
        exit(1);
    }

    int dir_fd = open(dir, O_PATH | O_CLOEXEC);
    if (dir_fd < 0) {
        perror("open");
        exit(1);
    }
    struct landlock_path_beneath_attr rule = { .allowed_access = allowed, .parent_fd = dir_fd };
    if (syscall(SYS_landlock_add_rule, ruleset, LANDLOCK_RULE_PATH_BENEATH, &rule, 0)) {
        perror("landlock_add_rule");
        exit(1);
    }
    close(dir_fd);

    /* An unprivileged process must set no_new_privs before it can restrict itself. */
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)) {
        perror("PR_SET_NO_NEW_PRIVS");
        exit(1);
    }
    if (syscall(SYS_landlock_restrict_self, ruleset, 0)) {
        perror("landlock_restrict_self");
        exit(1);
    }
    close(ruleset);
}
C
chown learner:learner "$ws/restrict.c"
