set -euo pipefail
cd /home/learner/lessons/make/broken
printf 'CC = gcc\nCFLAGS = -Wall\n\napp: main.o greet.o\n\t$(CC) -o app main.o greet.o\n\nmain.o: main.c greet.h\n\t$(CC) $(CFLAGS) -c main.c\n\ngreet.o: greet.c greet.h\n\t$(CC) $(CFLAGS) -c greet.c\n\n.PHONY: clean\nclean:\n\trm -f app *.o\n' > Makefile
