set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace core-dumps-and-valgrind
ws=$LEARNER_HOME/lessons/core-dumps-and-valgrind
record=/var/lib/linuxcourse/bd-core-leaky
if [ -f "$record" ] && [ -x "$ws/leaky/leaky" ]; then
    exit 0
fi
rm -rf "$ws/leaky"
install -d -o learner -g learner "$ws/leaky"
install -d -m 700 /var/lib/linuxcourse
s1=$(( 20 + RANDOM % 60 ))      # size of each leaked scratch block
n1=$(( 2 + RANDOM % 5 ))        # how many are leaked
s2=$(( 100 + RANDOM % 300 ))    # size of the data owned by a leaked holder
s3=$(( 500 + RANDOM % 400 ))    # size of the cache that stays reachable
cat > "$ws/leaky/leaky.c" <<C
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct holder {
    char *data;
};

static char *cache;

static void warm_cache(void) {
    cache = malloc($s3);
    strcpy(cache, "warm");
}

static void scratch_work(int rounds) {
    for (int i = 0; i < rounds; i++) {
        char *tmp = malloc($s1);
        snprintf(tmp, $s1, "round %d", i);
        printf("%s\\n", tmp);
    }
}

static void make_holder(void) {
    struct holder *h = malloc(sizeof *h);
    h->data = malloc($s2);
    strcpy(h->data, "held");
    printf("%s\\n", h->data);
}

int main(void) {
    warm_cache();
    scratch_work($n1);
    make_holder();
    printf("%s\\n", cache);
    return 0;
}
C
gcc -g -O0 -o "$ws/leaky/leaky" "$ws/leaky/leaky.c"
report=$(cd "$ws/leaky" && valgrind --leak-check=full ./leaky 2>&1 >/dev/null || true)
num() { printf '%s\n' "$report" | sed -n "s/^==[0-9]*== *$1: \([0-9,]*\) bytes.*/\1/p" | tr -d ','; }
printf 'definitely=%s\nindirectly=%s\nreachable=%s\n' "$(num 'definitely lost')" "$(num 'indirectly lost')" "$(num 'still reachable')" > "$record"
chmod 600 "$record"
chown -R learner:learner "$ws/leaky"
