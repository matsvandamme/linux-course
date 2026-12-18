set -euo pipefail
cat > /home/learner/lessons/core-dumps-and-valgrind/tally/tally.c <<'C'
#include <stdio.h>
#include <stdlib.h>

struct report {
    int count;
    long sum;
    char *label;
};

static char *make_label(int n) {
    char *label = malloc(32);
    snprintf(label, 32, "%d numbers", n);
    return label;
}

static long sum_array(const int *v, int n) {
    long total = 0;
    for (int i = 0; i < n; i++)
        total += v[i];
    return total;
}

static struct report *build_report(const int *v, int n) {
    struct report *r = malloc(sizeof *r);
    r->count = n;
    r->sum = sum_array(v, n);
    r->label = make_label(n);
    return r;
}

int main(int argc, char **argv) {
    int n = argc - 1;
    int *v = malloc(n * sizeof *v);
    for (int i = 0; i < n; i++)
        v[i] = atoi(argv[i + 1]);
    struct report *r = build_report(v, n);
    printf("%s: sum %ld\n", r->label, r->sum);
    printf("first number: %d\n", v[0]);
    free(v);
    free(r->label);
    free(r);
    return 0;
}
C
