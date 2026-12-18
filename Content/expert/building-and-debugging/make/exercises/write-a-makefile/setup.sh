set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace make
ws=$LEARNER_HOME/lessons/make
dir=$ws/calc
[ -f "$dir/main.c" ] && exit 0
install -d -o learner -g learner "$dir"
cat > "$dir/types.h" <<'C'
typedef long num;
C
cat > "$dir/ops.h" <<'C'
#include "types.h"

num add(num a, num b);
num mul(num a, num b);
C
cat > "$dir/ops.c" <<'C'
#include "ops.h"

num add(num a, num b) { return a + b; }
num mul(num a, num b) { return a * b; }
C
cat > "$dir/util.h" <<'C'
#include "types.h"

void show(const char *label, num value);
C
cat > "$dir/util.c" <<'C'
#include <stdio.h>
#include "util.h"

void show(const char *label, num value) {
    printf("%s = %ld\n", label, (long)value);
}
C
cat > "$dir/greeting.c" <<'C'
#include <stdio.h>

void banner(void) {
    puts("calc ready");
}
C
cat > "$dir/main.c" <<'C'
#include "ops.h"
#include "util.h"

void banner(void);

int main(void) {
    banner();
    show("2 + 3", add(2, 3));
    show("4 * 5", mul(4, 5));
    return 0;
}
C
chown -R learner:learner "$dir"
