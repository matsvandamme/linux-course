set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace core-dumps-and-valgrind
ws=$LEARNER_HOME/lessons/core-dumps-and-valgrind
record=/var/lib/linuxcourse/bd-core-report

# 1. Walkthrough programs for the lesson text.
if [ ! -f "$ws/demo/crash.c" ]; then
    install -d -o learner -g learner "$ws/demo"
    cat > "$ws/demo/crash.c" <<'C'
#include <stdio.h>

struct node {
    int value;
    struct node *next;
};

static int last_value(struct node *n) {
    while (n->next)
        n = n->next;
    return n->value;
}

int main(void) {
    struct node only = { 1, NULL };
    fprintf(stderr, "last of one: %d\n", last_value(&only));
    fprintf(stderr, "last of nothing: %d\n", last_value(NULL));
    return 0;
}
C
    cat > "$ws/demo/memdemo.c" <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int main(void) {
    int *a = malloc(4 * sizeof *a);
    for (int i = 0; i < 4; i++)
        a[i] = i * i;
    printf("past the end: %d\n", a[4]);
    free(a);
    printf("after free: %d\n", a[0]);
    char *lost = malloc(100);
    strcpy(lost, "nobody frees me");
    int unset;
    if (unset > 3)
        puts("unset was big");
    return 0;
}
C
    chown -R learner:learner "$ws/demo"
fi

# 2. The exercise: a program that crashes in one of three functions, depending on a random choice.
if [ -f "$record" ] && [ -x "$ws/victim/report" ]; then
    exit 0
fi
rm -rf "$ws/victim"
install -d -o learner -g learner "$ws/victim"
install -d -m 700 /var/lib/linuxcourse
case $(( RANDOM % 3 )) in
    0) fn=read_sensor;  a=9; b=$(( 1 + RANDOM % 4 )); c=$(( 1 + RANDOM % 4 )) ;;
    1) fn=scale_sensor; a=$(( 1 + RANDOM % 4 )); b=9; c=$(( 1 + RANDOM % 4 )) ;;
    2) fn=log_sensor;   a=$(( 1 + RANDOM % 4 )); b=$(( 1 + RANDOM % 4 )); c=9 ;;
esac
cat > "$ws/victim/report.c" <<C
#include <stdio.h>

struct sensor {
    int id;
    int value;
};

static struct sensor sensors[] = { {1, 17}, {2, 23}, {3, 31}, {4, 42} };

static struct sensor *find_sensor(int id) {
    for (unsigned i = 0; i < sizeof sensors / sizeof sensors[0]; i++)
        if (sensors[i].id == id)
            return &sensors[i];
    return NULL;
}

static int read_sensor(int id) {
    struct sensor *s = find_sensor(id);
    return s->value;
}

static int scale_sensor(int id) {
    struct sensor *s = find_sensor(id);
    int scaled = s->value * 10;
    return scaled;
}

static int log_sensor(int id) {
    struct sensor *s = find_sensor(id);
    fprintf(stderr, "sensor %d = %d\\n", s->id, s->value);
    return s->value;
}

int main(void) {
    int a = read_sensor($a);
    int b = scale_sensor($b);
    int c = log_sensor($c);
    printf("%d %d %d\\n", a, b, c);
    return 0;
}
C
line=$(awk -v fn="$fn" 'index($0, "static int " fn "(") == 1 { found = 1; next } found && /s->/ { print NR; exit }' "$ws/victim/report.c")
printf 'function=%s\nline=%s\n' "$fn" "$line" > "$record"
chmod 600 "$record"
gcc -g -O0 -o "$ws/victim/report" "$ws/victim/report.c"
chown -R learner:learner "$ws/victim"
