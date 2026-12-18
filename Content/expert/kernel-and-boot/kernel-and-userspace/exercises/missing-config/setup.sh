set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace kernel-and-userspace
ws=/home/learner/lessons/kernel-and-userspace
rec=/var/lib/linuxcourse/kb-userspace-lookup

install -d -m 755 /var/lib/linuxcourse
# A random 16-bit id decides which configuration file the program looks for. The id exists only
# as a number in the binary (the file name is built at run time), so `strings` won't show it.
if [ ! -s "$rec" ] || [ ! -x "$ws/kb-lookup" ]; then
    id=$(od -An -N2 -tu2 /dev/urandom | tr -d ' ')
    hex=$(printf '%04x' "$id")
    src=$(mktemp --suffix=.c)
    cat > "$src" <<CSRC
#include <stdio.h>
int main(void) {
    char path[64];
    snprintf(path, sizeof path, "/etc/kb-%04x.conf", $id);
    FILE *f = fopen(path, "r");
    if (!f) {
        puts("no configuration found, using built-in defaults");
        return 0;
    }
    puts("configuration loaded");
    fclose(f);
    return 0;
}
CSRC
    gcc -O1 -o "$ws/kb-lookup" "$src"
    rm -f "$src" "/etc/kb-$hex.conf"
    chown learner:learner "$ws/kb-lookup"
    chmod 755 "$ws/kb-lookup"
    printf '/etc/kb-%s.conf\n' "$hex" > "$rec"
    chmod 600 "$rec"
fi
