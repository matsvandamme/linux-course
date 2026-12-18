set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace strace

ws=$LEARNER_HOME/lessons/strace
bin=$ws/bin
record=/var/lib/linuxcourse/pf-strace-port

# Keep the current program and port (setup must be idempotent).
if [ -f "$record" ] && [ -x "$bin/pf-fetch" ]; then
    exit 0
fi

# A random unused port.
while :; do
    port=$(( 20000 + RANDOM % 10000 ))
    ss -H -ltn "sport = :$port" | grep . >/dev/null || break
done
install -d -m 755 "$bin"
src=$(mktemp --suffix=.c)
cat > "$src" <<'CSRC'
/* pf-fetch: connects to a local service whose port was fixed at build time. */
#include <arpa/inet.h>
#include <netinet/in.h>
#include <stdio.h>
#include <sys/socket.h>
#include <unistd.h>

int main(void) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    struct sockaddr_in addr = { .sin_family = AF_INET, .sin_port = htons(SERVICE_PORT) };
    inet_pton(AF_INET, "127.0.0.1", &addr.sin_addr);
    if (connect(fd, (struct sockaddr *)&addr, sizeof addr) < 0) {
        fputs("pf-fetch: could not reach the service\n", stderr);
        return 1;
    }
    puts("pf-fetch: connected");
    close(fd);
    return 0;
}
CSRC
gcc -O1 -DSERVICE_PORT="$port" -o "$bin/pf-fetch" "$src"
rm -f "$src"
chmod 755 "$bin/pf-fetch"
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$port" > "$record"
chmod 600 "$record"
