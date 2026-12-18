set -euo pipefail
cat > /home/learner/lessons/compiling-c/stats.c <<'C'
#include <stdio.h>
#include <stdlib.h>

long sum(const int *v, size_t n) {
    long total = 0;
    for (size_t i = 0; i < n; i++)
        total += v[i];
    return total;
}

int largest(const int *v, size_t n) {
    int best = v[0];
    for (size_t i = 1; i < n; i++)
        if (v[i] > best)
            best = v[i];
    return best;
}

void report(const char *label, long value) {
    printf("%s: %ld\n", label, value);
}

int main(int argc, char **argv) {
    int *v = calloc(argc, sizeof *v);
    for (int i = 1; i < argc; i++)
        v[i - 1] = atoi(argv[i]);
    report("sum", sum(v, argc - 1));
    report("max", largest(v, argc - 1));
    free(v);
    return 0;
}
C
