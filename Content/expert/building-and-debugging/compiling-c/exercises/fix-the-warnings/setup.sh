set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace compiling-c
ws=$LEARNER_HOME/lessons/compiling-c
[ -f "$ws/stats.c" ] && exit 0
cat > "$ws/stats.c" <<'C'
#include <stdio.h>
#include <stdlib.h>

long sum(const int *v, size_t n) {
    long total;
    for (int i = 0; i < n; i++)
        total += v[i];
    return total;
}

int largest(const int *v, size_t n) {
    int best = v[0];
    for (size_t i = 1; i < n; i++)
        if (v[i] > best)
            best = v[i];
}

void report(const char *label, long value, int verbose) {
    printf("%s: %d\n", label, value);
}

int main(int argc, char **argv) {
    int unused = 0;
    int *v = calloc(argc, sizeof *v);
    for (int i = 1; i < argc; i++)
        v[i - 1] = atoi(argv[i]);
    report("sum", sum(v, argc - 1), 0);
    report("max", largest(v, argc - 1), 0);
    free(v);
    return 0;
}
C
chown learner:learner "$ws/stats.c"
