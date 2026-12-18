set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace core-dumps-and-valgrind
ws=$LEARNER_HOME/lessons/core-dumps-and-valgrind
dir=$ws/tally
ref=/var/lib/linuxcourse/bd-core-tally-ref.c
if [ -f "$ref" ] && [ -f "$dir/tally.c" ]; then
    exit 0
fi
rm -rf "$dir"
install -d -o learner -g learner "$dir"
install -d -m 700 /var/lib/linuxcourse

# Four possible mistakes; pick at least one memory error (m1 or m2) and one leak (m3 or m4).
while :; do
    m1=$(( RANDOM % 2 )); m2=$(( RANDOM % 2 )); m3=$(( RANDOM % 2 )); m4=$(( RANDOM % 2 ))
    if [ $((m1 + m2)) -ge 1 ] && [ $((m3 + m4)) -ge 1 ]; then break; fi
done
gen() {  # gen m1 m2 m3 m4
    local lt='<' ; [ "$1" = 1 ] && lt='<='
    cat <<C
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
    for (int i = 0; i $lt n; i++)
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
C
    if [ "$2" = 1 ]; then
        printf '    free(v);\n    printf("first number: %%d\\n", v[0]);\n'
    else
        printf '    printf("first number: %%d\\n", v[0]);\n    free(v);\n'
    fi
    [ "$3" = 1 ] || printf '    free(r->label);\n'
    [ "$4" = 1 ] || printf '    free(r);\n'
    printf '    return 0;\n}\n'
}
gen 0 0 0 0 > "$ref"
chmod 600 "$ref"
gen "$m1" "$m2" "$m3" "$m4" > "$dir/tally.c"
gcc -g -O0 -o "$dir/tally" "$dir/tally.c"
chown -R learner:learner "$dir"
