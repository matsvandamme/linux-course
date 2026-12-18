# Build automation with make

A program of one file is compiled with one command. A program of fifty files is compiled with fifty, and after you edit one of them you don't want to type all fifty again, or wait for the forty-nine that didn't change. `make` solves both problems: you describe **what depends on what** once, and it works out the smallest set of commands that brings everything up to date. This lesson builds the idea up from a three-line rule to a Makefile that is correct about header files.

## Rules, targets and prerequisites

A Makefile is a list of **rules**:

```text
target: prerequisites
	recipe
```

- The **target** is a file you want to build.
- The **prerequisites** are the files it's built from.
- The **recipe** is the shell command (or commands) that builds it. Each line of the recipe starts with a **tab** character.

`make` compares **modification times**. If the target doesn't exist, or any prerequisite is newer than it, `make` runs the recipe; otherwise the target is up to date and nothing happens. Prerequisites are themselves targets of other rules, so `make` follows the chain until it reaches source files.

Your lesson folder `~/lessons/make/hello` has a three-file program (`hello.c`, `greet.c`, `greet.h`) and some small makefiles. `-f` tells make which file to read, because normally the file is just called `Makefile` and you don't need the option. Here is the first one:

```console verify=output
$ cd ~/lessons/make/hello
$ cat explicit.mk
hello: hello.o greet.o
	gcc -o hello hello.o greet.o

hello.o: hello.c greet.h
	gcc -Wall -c hello.c

greet.o: greet.c greet.h
	gcc -Wall -c greet.c
$ rm -f hello *.o
$ make -f explicit.mk
gcc -Wall -c hello.c
gcc -Wall -c greet.c
gcc -o hello hello.o greet.o
```

With no target named, `make` builds the **first** target in the file, here `hello`. It saw that `hello` needs `hello.o` and `greet.o`, found that neither exists, built each from its rule, and finally linked. Make prints each recipe line before it runs it.

### Incremental builds

Run it again, then change one source file and run it a third time. `-n` ("dry run") prints what *would* be done without running anything, which is the best way to ask make what it thinks is out of date:

```console verify=output
$ cd ~/lessons/make/hello
$ make -f explicit.mk
make: 'hello' is up to date.
$ touch greet.c
$ make -n -f explicit.mk
gcc -Wall -c greet.c
gcc -o hello hello.o greet.o
$ touch greet.h
$ make -n -f explicit.mk
gcc -Wall -c hello.c
gcc -Wall -c greet.c
gcc -o hello hello.o greet.o
```

`touch` just sets a file's modification time to now. Touching `greet.c` rebuilds `greet.o` and, because that's now newer than `hello`, the link, but `hello.o` is left alone. Touching the header `greet.h` rebuilds both objects, because both rules list it as a prerequisite. That's the whole point: **the prerequisites you write are the only things make knows**. C's `#include` is invisible to make, unless you list it.

> [!WARNING]
> The classic way to get a stale build is a missing header dependency: you change a `struct` in a header, make doesn't rebuild the objects that use it, and the program crashes in strange ways. If a build behaves oddly after a header change, run `make -B` (or `make clean` first) to rebuild everything, then fix the rules.

### The tab

The recipe must start with a tab. Spaces look the same on screen, but make doesn't accept them. `cat -A` shows a tab as `^I` and the end of each line as `$`:

```console verify=output exit=2
$ cd ~/lessons/make/hello
$ cat -A spaces.mk
hello: hello.o greet.o$
    gcc -o hello hello.o greet.o$
$ make -f spaces.mk
spaces.mk:2: *** missing separator.  Stop.
```

"Missing separator" is make's way of saying it expected `:` or `=` on that line because it didn't recognise a recipe. Whenever you see it, check the indentation. Editors that turn tabs into spaces, or text pasted from a web page, are the usual cause; in vim, `:set noexpandtab` fixes it for the file.

## Variables and automatic variables

Repeating `gcc -Wall` in every rule is how typos start. Make has **variables**, set with `NAME = value` and used as `$(NAME)`. Three conventional names are worth following, because make's own built-in rules use them too:

- `CC` is the C compiler (`cc` unless you set it);
- `CFLAGS` is the flags for compiling;
- `LDFLAGS` and `LDLIBS` are flags and libraries for linking.

Inside a recipe, make fills in **automatic variables** describing the rule being run:

| Variable | Meaning |
|---|---|
| `$@` | the target |
| `$<` | the first prerequisite |
| `$^` | all prerequisites, without duplicates |

A **pattern rule** with `%` as a wildcard describes how to build a whole family of files. `%.o: %.c` says "any `.o` file is built from the `.c` file with the same name". Combine them and the Makefile no longer repeats itself:

```console verify=output
$ cd ~/lessons/make/hello
$ cat vars.mk
CC = gcc
CFLAGS = -Wall
OBJS = hello.o greet.o

hello: $(OBJS)
	$(CC) -o $@ $^

%.o: %.c
	$(CC) $(CFLAGS) -c -o $@ $<

hello.o greet.o: greet.h
$ rm -f hello *.o
$ make -f vars.mk
gcc -Wall -c -o hello.o hello.c
gcc -Wall -c -o greet.o greet.c
gcc -o hello hello.o greet.o
$ ./hello
Hello, make!
```

The last line, `hello.o greet.o: greet.h`, has **no recipe**. It only adds a prerequisite to the objects; the recipe still comes from the pattern rule. This is the place to list header dependencies.

### Overriding variables from the command line

A variable set on the make command line wins over the same variable inside the Makefile. That lets you change how things are built without editing anything. `-B` ("always make") treats every target as out of date, and `-n` prints without running:

```console verify=output
$ cd ~/lessons/make/hello
$ make -n -B -f vars.mk CFLAGS='-O2 -g'
gcc -O2 -g -c -o hello.o hello.c
gcc -O2 -g -c -o greet.o greet.c
gcc -o hello hello.o greet.o
$ make -n -B -f vars.mk CC=clang
clang -Wall -c -o hello.o hello.c
clang -Wall -c -o greet.o greet.c
clang -o hello hello.o greet.o
```

That is why a well-behaved Makefile writes `$(CC)` and `$(CFLAGS)` and never a hard-coded `gcc -O2`: whoever builds the program, whether a packager cross-compiling or you with a debug build, can change them.

### make already knows how to compile C

`make` has **built-in rules** for common conversions, which use exactly those variables. You can see one by letting make build an object without any recipe. The shortest useful Makefile is only dependencies:

```console verify=output
$ cd ~/lessons/make/hello
$ cat tiny.mk
CFLAGS = -Wall
hello: hello.o greet.o
hello.o greet.o: greet.h
$ rm -f hello *.o
$ make -f tiny.mk
cc -Wall   -c -o hello.o hello.c
cc -Wall   -c -o greet.o greet.c
cc   hello.o greet.o   -o hello
```

Make found `hello.c` for `hello.o`, built it with its built-in rule, which runs `$(CC) $(CFLAGS) $(CPPFLAGS) $(TARGET_ARCH) -c -o $@ $<` (the empty variables leave the extra spaces), and linked with the built-in link rule. `make -p` prints the whole database of built-in rules, and `make -r` turns them off. Writing the rules yourself, as above, is clearer to a reader; the built-in ones explain mysterious `cc` lines in other people's build logs.

## Phony targets

Not every target is a file. `clean` is the usual example, a name for "delete the build products". If a file called `clean` ever exists, make sees the target as up to date, because it has no prerequisites that could be newer, and silently does nothing:

```console verify=output
$ cd ~/lessons/make/hello
$ cat noclean.mk
clean:
	rm -f hello hello.o greet.o
$ touch clean
$ make -f noclean.mk clean
make: 'clean' is up to date.
```

Declare such targets with the special target `.PHONY`. Make then runs the recipe every time, whatever files exist:

```console verify=output
$ cd ~/lessons/make/hello
$ cat final.mk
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
$ rm -f hello *.o
$ make -f final.mk
gcc -Wall -c -o hello.o hello.c
gcc -Wall -c -o greet.o greet.c
gcc -o hello hello.o greet.o
$ make -f final.mk clean
rm -f hello hello.o greet.o
$ rm -f clean
```

Other conventional phony targets are `all` (build everything, first in the file so it's the default), `install` and `test`.

::exercise[fix-the-makefile]

## Letting gcc find the header dependencies

Listing headers by hand works until a header includes another header, or someone adds an `#include` and forgets the Makefile. The compiler already knows exactly which files it read, so ask it. `gcc -MM` prints a make rule for a source file, leaving out system headers. Here is the `main.c` of the next exercise (it includes `ops.h`, which includes `types.h`):

```console verify=output
$ cd ~/lessons/make/calc
$ gcc -MM main.c
main.o: main.c ops.h types.h util.h
```

Integrate this in the build with two options on the compile step, which write that rule to a `.d` file as a side effect of compiling: `-MMD` produces `main.d` next to `main.o`, and `-MP` adds an empty rule for each header so that deleting a header doesn't break the build. Then include all the `.d` files in the Makefile:

```text
%.o: %.c
	$(CC) $(CFLAGS) -MMD -MP -c -o $@ $<

-include $(OBJS:.o=.d)
```

`$(OBJS:.o=.d)` replaces the `.o` suffix with `.d` in each word of `OBJS`. The leading `-` on `include` tells make to ignore files that don't exist yet: on the first build there are no `.d` files, but then there are no objects either, so everything is built anyway. Make has now learned the real dependencies from the compiler, and they update themselves on every build.

> [!TIP]
> To build faster on a multi-core machine, run `make -j4` (or `make -j$(nproc)`): make runs independent recipes at the same time. It only works well if your dependencies are *correct*, since make is free to run any two recipes in parallel that you haven't ordered with a prerequisite. A hidden missing dependency that "worked" in a serial build is exactly what `-j` finds.

::exercise[write-a-makefile]

## What you learned

- A rule is `target: prerequisites` with a **tab**-indented recipe; make rebuilds a target when it's missing or older than any prerequisite, and `make -n` shows what it would do.
- Variables (`CC`, `CFLAGS`) can be overridden from the command line; `$@`, `$<` and `$^` are the target and prerequisites inside a recipe; `%.o: %.c` is a pattern rule.
- Header files are invisible to make unless they're prerequisites: list them, or generate them with `gcc -MMD -MP` and `-include`.
- Targets that aren't files, such as `clean`, belong under `.PHONY`.
