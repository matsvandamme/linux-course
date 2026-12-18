set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace strace

ws=$LEARNER_HOME/lessons/strace
bin=$ws/bin
record=/var/lib/linuxcourse/pf-strace-cfg

# Keep the current program and path (setup must be idempotent).
if [ -f "$record" ] && [ -x "$bin/pf-report" ]; then
    exit 0
fi

hex=$(head -c 3 /dev/urandom | od -An -tx1 | tr -d ' \n')
install -d -m 755 "$bin"        # root-owned, so the learner can run the program but not replace it
src=$(mktemp --suffix=.c)
cat > "$src" <<'CSRC'
/* pf-report: reads its configuration from a path compiled in at build time. */
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(void) {
    const char *home = getenv("HOME");
    char rc[256];
    if (home) {                              /* optional per-user settings: fine if missing */
        snprintf(rc, sizeof rc, "%s/.pf-reportrc", home);
        int rcfd = open(rc, O_RDONLY);
        if (rcfd >= 0) close(rcfd);
    }
    int fd = open(CONF_PATH, O_RDONLY);      /* required */
    if (fd < 0) {
        fputs("pf-report: cannot load its configuration\n", stderr);
        return 1;
    }
    char buf[4096];
    ssize_t n = read(fd, buf, sizeof buf);
    close(fd);
    int lines = 0;
    for (ssize_t i = 0; i < n; i++)
        if (buf[i] == '\n') lines++;
    printf("pf-report: configuration loaded (%d lines)\n", lines);
    return 0;
}
CSRC
gcc -O1 -DCONF_PATH="\"/etc/pf-strace-cfg-$hex/report.conf\"" -o "$bin/pf-report" "$src"
rm -f "$src"
chmod 755 "$bin/pf-report"
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$hex" > "$record"
chmod 600 "$record"
