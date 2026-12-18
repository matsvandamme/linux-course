set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace strace

ws=$LEARNER_HOME/lessons/strace
bin=$ws/bin
# Keep the current program (setup must be idempotent).
[ -x "$bin/pf-crunch" ] && exit 0

mode=$(( RANDOM % 4 ))
loops=$(( 20000 + RANDOM % 20000 ))
install -d -m 755 "$bin"
src=$(mktemp --suffix=.c)
cat > "$src" <<'CSRC'
/* pf-crunch: does its work by calling one system call over and over. */
#include <fcntl.h>
#include <unistd.h>

int main(void) {
    int in = open("/dev/zero", O_RDONLY);
    int out = open("/dev/null", O_WRONLY);
    char c = 'x';
    for (int i = 0; i < LOOPS; i++) {
        switch (MODE) {
        case 0: getppid(); break;
        case 1: if (read(in, &c, 1) < 0) return 1; break;
        case 2: if (write(out, &c, 1) < 0) return 1; break;
        default: lseek(in, 0, SEEK_CUR); break;
        }
    }
    return 0;
}
CSRC
gcc -O1 -DMODE="$mode" -DLOOPS="$loops" -o "$bin/pf-crunch" "$src"
rm -f "$src"
chmod 755 "$bin/pf-crunch"
