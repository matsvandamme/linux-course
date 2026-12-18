set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace capabilities
ws=/home/learner/lessons/capabilities
record=/var/lib/linuxcourse/si-capabilities-secret
install -d -m 755 /opt/si-capabilities
install -d -m 700 /var/lib/linuxcourse

if [ -f "$record" ] && [ -x "$ws/stuck/reader" ] && [ -f /opt/si-capabilities/secret.txt ]; then exit 0; fi

install -d -o learner -g learner "$ws/stuck"
token=$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')
printf 'token-%s\n' "$token" > /opt/si-capabilities/secret.txt
chmod 600 /opt/si-capabilities/secret.txt
chown root:root /opt/si-capabilities/secret.txt

cat > "$ws/stuck/reader.c" <<'C'
/* Prints a file that only root may read. */
#include <stdio.h>

int main(void)
{
    char line[128];
    FILE *f = fopen("/opt/si-capabilities/secret.txt", "r");
    if (!f) {
        perror("secret.txt");
        return 1;
    }
    while (fgets(line, sizeof line, f))
        fputs(line, stdout);
    return 0;
}
C
chown learner:learner "$ws/stuck/reader.c"
gcc -Wall -o "$ws/stuck/reader" "$ws/stuck/reader.c"
chown learner:learner "$ws/stuck/reader"
wrong=(cap_dac_read_search cap_sys_ptrace cap_net_admin)
setcap "${wrong[$(( RANDOM % 3 ))]}=ep" "$ws/stuck/reader"
printf 'token-%s\n' "$token" > "$record"
chmod 600 "$record"
