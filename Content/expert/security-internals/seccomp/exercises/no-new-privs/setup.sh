set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace seccomp
install -d -m 755 /opt/si-seccomp

if ! getent passwd si-svc >/dev/null; then
    while :; do
        uid=$(( 2000 + RANDOM % 1000 ))
        getent passwd "$uid" >/dev/null || getent group "$uid" >/dev/null || break
    done
    useradd -r -M -u "$uid" -U -s /usr/sbin/nologin si-svc
fi

if [ ! -x /usr/local/bin/si-idcheck ] || [ ! -u /usr/local/bin/si-idcheck ]; then
    cat > /opt/si-seccomp/si-idcheck.c <<'C'
#include <stdio.h>
#include <unistd.h>

int main(void)
{
    printf("uid=%d euid=%d\n", (int)getuid(), (int)geteuid());
    return 0;
}
C
    gcc -Wall -o /usr/local/bin/si-idcheck /opt/si-seccomp/si-idcheck.c
    chown si-svc:si-svc /usr/local/bin/si-idcheck
    chmod 4755 /usr/local/bin/si-idcheck
fi
