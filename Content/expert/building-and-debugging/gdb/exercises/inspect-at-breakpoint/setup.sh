set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace gdb
ws=$LEARNER_HOME/lessons/gdb
record=/var/lib/linuxcourse/bd-gdb-mixer

# 1. Walkthrough program for the lesson text.
if [ ! -f "$ws/demo/demo.c" ]; then
    install -d -o learner -g learner "$ws/demo"
    cat > "$ws/demo/demo.c" <<'C'
#include <stdio.h>

struct item {
    const char *name;
    int qty;
    int price;
};

static int line_total(const struct item *it) {
    int total = it->qty * it->price;
    return total;
}

static int order_total(const struct item *items, int n) {
    int sum = 0;
    for (int i = 0; i < n; i++) {
        sum += line_total(&items[i]);
    }
    return sum;
}

int main(void) {
    struct item cart[] = { {"pen", 3, 2}, {"book", 2, 15}, {"lamp", 1, 40} };
    int total = order_total(cart, 3);
    printf("total: %d\n", total);
    return 0;
}
C
    cat > "$ws/demo/trace.gdb" <<'GDB'
set pagination off
break line_total
commands
  silent
  printf "line_total: %s x %d\n", it->name, it->qty
  continue
end
run
GDB
    chown -R learner:learner "$ws/demo"
fi

# 2. The exercise: a program with random constants; the answer is only visible at run time.
if [ -f "$record" ] && [ -x "$ws/mixer/mixer" ]; then
    exit 0
fi
rm -rf "$ws/mixer"
install -d -o learner -g learner "$ws/mixer"
install -d -m 700 /var/lib/linuxcourse
k1=$(( (RANDOM % 4000) * 2 + 1001 ))
shift_by=$(( 5 + RANDOM % 8 ))
seed=$(( 10000 + RANDOM ))
step=$(( 3 + RANDOM % 90 ))
call=$(( 4 + RANDOM % 5 ))
body() {
cat <<C
#include <stdio.h>
$1
static unsigned mix(unsigned state, unsigned input) {
    unsigned scrambled = state * $k1 + input;
    scrambled ^= scrambled >> $shift_by;
$2
    return scrambled;
}

int main(void) {
    unsigned state = $seed;
    for (unsigned round = 1; round <= 9; round++) {
        state = mix(state, round * $step);
    }
    printf("final state: %u\\n", state);
    return 0;
}
C
}
body "" "" > "$ws/mixer/mixer.c"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
body '' '    fprintf(stderr, "%u %u\n", state, scrambled);' > "$tmp/trace.c"
gcc -O0 -o "$tmp/trace" "$tmp/trace.c"
line=$("$tmp/trace" 2>&1 >/dev/null | sed -n "${call}p")
printf 'call=%s\nstate=%s\nreturns=%s\n' "$call" "${line% *}" "${line#* }" > "$record"
chmod 600 "$record"
gcc -g -O0 -o "$ws/mixer/mixer" "$ws/mixer/mixer.c"
printf 'Call number: %s\n' "$call" > "$ws/mixer/task.txt"
chown -R learner:learner "$ws/mixer"
