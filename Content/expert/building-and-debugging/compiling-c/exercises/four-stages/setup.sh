set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace compiling-c
ws=$LEARNER_HOME/lessons/compiling-c
record=/var/lib/linuxcourse/bd-compiling-c-limit

# Walkthrough source for the lesson text.
if [ ! -f "$ws/hello.c" ]; then
    cat > "$ws/hello.c" <<'C'
#include <stdio.h>

#define GREETING "Hello"
#define SQUARE(x) ((x) * (x))

int main(void) {
    int side = 7;
    printf(GREETING ", area %d\n", SQUARE(side + 1));
    return 0;
}
C
    cat > "$ws/calc.c" <<'C'
static int square(int x) { return x * x; }

int area(int side) { return square(side + 1); }
C
    chown learner:learner "$ws/hello.c" "$ws/calc.c"
fi

# The exercise: a program with a random constant that only the preprocessor expands.
if [ -f "$record" ] && [ -f "$ws/app/app.c" ]; then
    exit 0
fi
install -d -m 700 /var/lib/linuxcourse
limit=$(( 20 + RANDOM % 70 ))
printf '%s\n' "$limit" > "$record"
chmod 600 "$record"
rm -rf "$ws/app"
install -d -o learner -g learner "$ws/app"
cat > "$ws/app/app.c" <<C
#include <stdio.h>

#define LIMIT $limit

int squares = LIMIT * LIMIT;

int main(void) {
    printf("limit %d squared is %d\\n", LIMIT, squares);
    return 0;
}
C
chown learner:learner "$ws/app/app.c"
