set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace capabilities
ws=/home/learner/lessons/capabilities
record=/var/lib/linuxcourse/si-capabilities-tool
install -d -m 755 /opt/si-capabilities
install -d -m 700 /var/lib/linuxcourse

# The demo program used in the lesson text.
install -d -o learner -g learner "$ws/demo"
cat > "$ws/demo/rawsock.c" <<'C'
#include <stdio.h>
#include <sys/socket.h>
#include <netinet/in.h>

int main(void)
{
    if (socket(AF_INET, SOCK_RAW, IPPROTO_ICMP) < 0) {
        perror("socket");
        return 1;
    }
    puts("raw socket opened");
    return 0;
}
C
chown learner:learner "$ws/demo/rawsock.c"

if [ -f "$record" ] && [ -x "$ws/tool/tool" ]; then exit 0; fi

install -d -o learner -g learner "$ws/tool"
variants=(net_raw chown kill fowner)
variant=${variants[$(( RANDOM % 4 ))]}
src=$ws/tool/tool.c
case $variant in
net_raw) cat > "$src" <<'C'
/* Tries one operation that normally needs a privilege, and reports whether it worked. */
#include <stdio.h>
#include <sys/socket.h>
#include <netinet/in.h>

int main(void)
{
    if (socket(AF_INET, SOCK_RAW, IPPROTO_ICMP) < 0) {
        perror("socket(AF_INET, SOCK_RAW, IPPROTO_ICMP)");
        return 1;
    }
    puts("ok: opened a raw ICMP socket");
    return 0;
}
C
;;
chown) cat > "$src" <<'C'
/* Tries one operation that normally needs a privilege, and reports whether it worked. */
#include <stdio.h>
#include <unistd.h>

int main(void)
{
    /* 65534 is the user "nobody". */
    if (chown("/home/learner/lessons/capabilities/tool/target.txt", 65534, (gid_t)-1) < 0) {
        perror("chown(target.txt, 65534)");
        return 1;
    }
    puts("ok: gave target.txt to another user");
    return 0;
}
C
printf 'a file that tool wants to give away\n' > "$ws/tool/target.txt"
chown learner:learner "$ws/tool/target.txt"
;;
kill) cat > "$src" <<'C'
/* Tries one operation that normally needs a privilege, and reports whether it worked. */
#include <signal.h>
#include <stdio.h>

int main(void)
{
    int pid;
    FILE *f = fopen("/opt/si-capabilities/target.pid", "r");
    if (!f || fscanf(f, "%d", &pid) != 1) {
        fprintf(stderr, "cannot read the target pid; use Reset Lesson\n");
        return 2;
    }
    /* Signal 0 sends nothing, but the kernel still checks whether we may signal that process. */
    if (kill(pid, 0) < 0) {
        perror("kill(pid, 0)");
        return 1;
    }
    puts("ok: may signal a process that belongs to root");
    return 0;
}
C
install -m 755 /usr/bin/sleep /opt/si-capabilities/si-target
pkill -x si-target 2>/dev/null || true
setsid /opt/si-capabilities/si-target infinity </dev/null >/dev/null 2>&1 &
for _ in $(seq 1 30); do pgrep -x si-target >/dev/null && break; sleep 0.1; done
pgrep -x si-target | awk 'NR == 1' > /opt/si-capabilities/target.pid
chmod 644 /opt/si-capabilities/target.pid
;;
fowner) cat > "$src" <<'C'
/* Tries one operation that normally needs a privilege, and reports whether it worked. */
#include <stdio.h>
#include <sys/stat.h>

int main(void)
{
    /* notes.txt belongs to root. Only its owner (or a privileged process) may change its mode. */
    if (chmod("/opt/si-capabilities/notes.txt", 0640) < 0) {
        perror("chmod(notes.txt, 0640)");
        return 1;
    }
    puts("ok: changed the mode of a file owned by root");
    return 0;
}
C
printf 'root-owned notes\n' > /opt/si-capabilities/notes.txt
chmod 644 /opt/si-capabilities/notes.txt
;;
esac
chown learner:learner "$src"
gcc -Wall -o "$ws/tool/tool" "$src"
chown learner:learner "$ws/tool/tool"
printf '%s\n' "$variant" > "$record"
chmod 600 "$record"
