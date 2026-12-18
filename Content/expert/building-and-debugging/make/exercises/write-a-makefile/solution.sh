set -euo pipefail
cd /home/learner/lessons/make/calc
cat > Makefile <<'MK'
CC = gcc
CFLAGS = -Wall -Wextra
SRCS = main.c ops.c util.c greeting.c
OBJS = $(SRCS:.c=.o)

calc: $(OBJS)
	$(CC) $(CFLAGS) -o $@ $^

%.o: %.c
	$(CC) $(CFLAGS) -MMD -MP -c -o $@ $<

-include $(OBJS:.o=.d)

.PHONY: clean
clean:
	rm -f calc $(OBJS) $(OBJS:.o=.d)
MK
