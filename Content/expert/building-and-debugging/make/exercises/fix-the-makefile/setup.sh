set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace make
ws=$LEARNER_HOME/lessons/make

# 1. Walkthrough project for the lesson text, with several small makefiles.
if [ ! -f "$ws/hello/hello.c" ]; then
    install -d -o learner -g learner "$ws/hello"
    cat > "$ws/hello/greet.h" <<'C'
void greet(const char *name);
C
    cat > "$ws/hello/greet.c" <<'C'
#include <stdio.h>
#include "greet.h"

void greet(const char *name) {
    printf("Hello, %s!\n", name);
}
C
    cat > "$ws/hello/hello.c" <<'C'
#include "greet.h"

int main(void) {
    greet("make");
    return 0;
}
C
    cat > "$ws/hello/explicit.mk" <<'MK'
hello: hello.o greet.o
	gcc -o hello hello.o greet.o

hello.o: hello.c greet.h
	gcc -Wall -c hello.c

greet.o: greet.c greet.h
	gcc -Wall -c greet.c
MK
    printf 'hello: hello.o greet.o\n    gcc -o hello hello.o greet.o\n' > "$ws/hello/spaces.mk"
    cat > "$ws/hello/vars.mk" <<'MK'
CC = gcc
CFLAGS = -Wall
OBJS = hello.o greet.o

hello: $(OBJS)
	$(CC) -o $@ $^

%.o: %.c
	$(CC) $(CFLAGS) -c -o $@ $<

hello.o greet.o: greet.h
MK
    cat > "$ws/hello/final.mk" <<'MK'
CC = gcc
CFLAGS = -Wall
OBJS = hello.o greet.o

hello: $(OBJS)
	$(CC) -o $@ $^

%.o: %.c
	$(CC) $(CFLAGS) -c -o $@ $<

hello.o greet.o: greet.h

.PHONY: clean
clean:
	rm -f hello $(OBJS)
MK
    cat > "$ws/hello/noclean.mk" <<'MK'
clean:
	rm -f hello hello.o greet.o
MK
    cat > "$ws/hello/tiny.mk" <<'MK'
CFLAGS = -Wall
hello: hello.o greet.o
hello.o greet.o: greet.h
MK
    chown -R learner:learner "$ws/hello"
fi

# 2. The exercise: a Makefile with four mistakes, around a greeting that differs per learner.
[ -f "$ws/broken/Makefile" ] && exit 0
word=$(printf 'alpha\nbravo\ncobalt\ndelta\nember\nfjord\ngamma\nhazel\n' | awk -v r=$RANDOM 'BEGIN { srand(r) } { a[NR] = $0 } END { print a[1 + int(rand() * NR)] }')
install -d -o learner -g learner "$ws/broken"
cat > "$ws/broken/greet.h" <<'C'
void greet(void);
C
cat > "$ws/broken/greet.c" <<C
#include <stdio.h>
#include "greet.h"

void greet(void) {
    puts("greetings from $word");
}
C
cat > "$ws/broken/main.c" <<'C'
#include "greet.h"

int main(void) {
    greet();
    return 0;
}
C
printf 'CC = gcc\nCFLAGS = -Wall\n\napp: main.o greet.o\n    $(CC) -o app main.o greeter.o\n\nmain.o: main.c\n\t$(CC) $(CFLAGS) -c main.c\n\ngreet.o: greet.c\n\t$(CC) $(CFLAGS) -c greet.c\n\nclean:\n\trm -f app *.o\n' > "$ws/broken/Makefile"
: > "$ws/broken/clean"
chown -R learner:learner "$ws/broken"
