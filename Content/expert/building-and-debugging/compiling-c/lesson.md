# Compiling a C program

`gcc hello.c -o hello` looks like one step, but it's four programs working in a row. Knowing which one is doing what turns baffling messages such as `undefined reference to 'foo'` or `implicit declaration` into pointers to the stage that failed. In this lesson you'll run the stages one at a time, make the compiler tell you what is wrong with your code, and see what optimisation and debugging information do to the result.

## The four stages

When you run `gcc`, you're running the **compiler driver**. It doesn't compile anything itself; it launches the real tools in order and passes each one's output to the next:

| Stage | Program | Input → output | Stop here with |
|---|---|---|---|
| 1. Preprocess | `cpp` | `hello.c` → `hello.i`: text with `#include`s pasted in and macros expanded | `gcc -E` |
| 2. Compile | `cc1` | `hello.i` → `hello.s`: assembly language, for your processor | `gcc -S` |
| 3. Assemble | `as` | `hello.s` → `hello.o`: an object file with machine code | `gcc -c` |
| 4. Link | `ld` | `hello.o` plus libraries → `hello`: the program | (no option) |

Your lesson folder, `~/lessons/compiling-c`, has a small program to try this on. `hello.c` uses two macros: a text constant and one with an argument.

```bash
cat ~/lessons/compiling-c/hello.c
```

### Stage 1: the preprocessor

The preprocessor only works on text. It knows nothing about C types or functions. `-E` stops after it and prints the result, and `-P` leaves out the `# 1 "file"` line markers that say where each line came from. The first lines of the output are the whole of `stdio.h` pasted in, so look at the end:

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc -E -P hello.c | tail -n 5
int main(void) {
    int side = 7;
    printf("Hello" ", area %d\n", ((side + 1) * (side + 1)));
    return 0;
}
```

`SQUARE(side + 1)` became `((side + 1) * (side + 1))`: a macro is a text substitution, which is why the macro's definition wraps every `x` in parentheses. Without them, `SQUARE(side + 1)` would expand to `side + 1 * side + 1`. `GREETING` was replaced by `"Hello"`, and the compiler proper will join the two adjacent string literals later.

### Stage 2: the compiler proper

`cc1` turns the preprocessed C into assembly, one line of human-readable text per machine instruction. This is where C is checked: types, syntax and most warnings come from this stage.

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc -S hello.c
$ ls hello.s
hello.s
$ awk '/\.file/ { print $2; exit }' hello.s
"hello.c"
```

Open `hello.s` with `less` if you're curious. The instructions inside depend on your processor: a Mac with Apple silicon runs ARM64 code in its Linux container, an Intel Mac runs x86-64, and the two files look nothing alike.

### Stage 3: the assembler

`as` turns the assembly into machine code and wraps it in an **object file**. `-c` means "compile, but don't link", and stops after this stage. Object files are in the ELF format, which you'll dissect in a later lesson.

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc -c hello.c
$ file -b hello.o | cut -d, -f1
ELF 64-bit LSB relocatable
$ nm hello.o
0000000000000000 T main
                 U printf
```

`nm` lists the **symbols** in an object file. `T` means the file defines `main` in its code (text) section. `U` means **undefined**: `hello.o` calls `printf` but doesn't contain it. This object isn't a program yet, and *relocatable* says the same: its addresses are still to be filled in.

### Stage 4: the linker

`ld` joins one or more object files and libraries, matches every undefined symbol with a definition, and writes the final executable. You don't normally call `ld` yourself: the driver does, with the right startup files and the C library. Give gcc the object file and it only links:

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc hello.o -o hello
$ ./hello
Hello, area 64
$ file -b hello | cut -d, -f1
ELF 64-bit LSB pie executable
```

*PIE*, a position-independent executable, is Ubuntu's default: the program can be loaded at a random address, which makes some attacks harder.

If `printf` had no definition anywhere, this is the stage that would fail, with `undefined reference to 'printf'`. A missing *declaration* (a forgotten `#include`) is the compiler's complaint instead; a missing *definition* is the linker's. That distinction tells you where to look.

### Watching the driver work

Add `-v` (verbose) and gcc prints every command it runs. The lines are long and contain your architecture, so this shows only the name of each program the driver launched:

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc -v -o hello hello.c 2>&1 | grep -E '/cc1 | as |/collect2 ' | awk '{ n = split($1, p, "/"); print p[n] }'
cc1
as
collect2
```

`cpp` isn't listed, because modern gcc runs the preprocessor inside `cc1`. `collect2` is a small wrapper that runs `ld`. To keep the intermediate files, use `-save-temps`:

```console verify=output
$ mkdir -p ~/lessons/compiling-c/temps && cd ~/lessons/compiling-c/temps
$ cp ../hello.c . && gcc -save-temps -c hello.c
$ ls
hello.c
hello.i
hello.o
hello.s
```

::exercise[four-stages]

## Warnings: let the compiler review your code

By default gcc is quiet about code that is legal C but probably wrong. You turn the reviewer on with options:

- `-Wall` enables a large set of warnings about constructions that are easy to avoid or fix. Despite the name, it isn't *all* of them.
- `-Wextra` adds more, such as unused parameters and comparisons between signed and unsigned numbers.
- `-Werror` turns every warning into an error, so the build fails. That's how a project keeps itself warning-free.

Compile your exercise file `stats.c`, which was written to be full of mistakes, and list only the warning flags, which the compiler prints in square brackets (the exact message wording depends on your locale, so this filters it down):

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc -Wall -Wextra -c stats.c 2>&1 | grep -o '\[-W[a-z=-]*\]' | sort
[-Wformat=]
[-Wreturn-type]
[-Wsign-compare]
[-Wunused-parameter]
[-Wunused-variable]
```

Each of those names a class of real bug:

| Warning | What it caught | Why it matters |
|---|---|---|
| `-Wformat` | `printf("%d", a_long)` | `printf` reads its arguments according to the format. The wrong conversion prints garbage, or worse. |
| `-Wreturn-type` | a function with a result that can end without `return` | the caller uses an undefined value; the C standard calls using it undefined behaviour |
| `-Wsign-compare` | `int i < size_t n` | `i` is converted to unsigned, so a negative number becomes huge and the loop never ends or never starts |
| `-Wunused-variable`, `-Wunused-parameter` | something declared but never used | often a typo, or a sign that part of the code is no longer called |

With `-Werror` the same compile fails. The compiler stops without creating an object file, and the exit status is non-zero, which is what `make` and CI systems look at:

```console verify=output exit=2
$ cd ~/lessons/compiling-c
$ rm -f stats.o
$ gcc -Wall -Wextra -Werror -c stats.c 2>/dev/null; echo "gcc exit status: $?"
gcc exit status: 1
$ ls stats.o
ls: cannot access 'stats.o': No such file or directory
```

> [!NOTE]
> You may see `-Wmaybe-uninitialized` mentioned in a warning list and not in the output above. Some warnings need **data-flow analysis**, which gcc only does when it optimises. `stats.c` also has a variable, `total`, that is added to before it's ever set. Compile it with `-O2` and the extra warning appears:

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc -Wall -Wextra -O2 -c stats.c 2>&1 | grep -o '\[-Wmaybe[a-z-]*\]' | sort -u
[-Wmaybe-uninitialized]
```

So turn warnings on together with the optimisation level you ship with, not only in the quick debug build.

::exercise[fix-the-warnings]

## Optimisation and debugging

`-O` options choose how hard the compiler works on the machine code:

| Option | Effect |
|---|---|
| `-O0` | no optimisation: the default; fastest to compile; code follows your source line by line |
| `-O1`, `-O2`, `-O3` | progressively more optimisation for speed; `-O2` is the usual choice for released software |
| `-Os` | optimise for **size**: like `-O2`, without the options that make the code bigger |
| `-Og` | optimise, but keep the **debugging experience** good; the GCC manual recommends it for the edit-compile-debug cycle |

Optimised code is what you want in production and a nuisance in a debugger. The compiler may inline functions, keep variables only in registers, reorder statements and delete code whose result is never used. Here is a tiny example: `calc.c` has a `static` function `square` that is only called by `area`. Compare the symbols of the two builds (`awk` picks out the symbol type and name, because the addresses differ by processor):

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc -O0 -c calc.c -o calc-O0.o && nm calc-O0.o | awk '{ print $2, $3 }'
T area
t square
$ gcc -O2 -c calc.c -o calc-O2.o && nm calc-O2.o | awk '{ print $2, $3 }'
T area
```

At `-O0` the function `square` exists as a lowercase `t` (a local symbol). At `-O2` it was inlined into `area`, so there's nothing left to put a breakpoint on. A debugger would show `<optimized out>` for variables the compiler never kept. A few bugs also behave differently at different levels, because code with undefined behaviour is free to turn out any way. Use `-O0` or `-Og` while you're hunting for a bug, and test at the level you ship.

### -g and DWARF

`-g` asks gcc to record **debugging information** in the DWARF format: which machine instructions belong to which source line, the names and types of variables and where they live, and the layout of structures. Debuggers and tools such as valgrind read it. It goes into separate sections of the ELF file that aren't loaded when the program runs, so `-g` doesn't make the program slower. It does make the file bigger.

```console verify=output
$ cd ~/lessons/compiling-c
$ gcc -g -o hello-g hello.c
$ readelf -S -W hello-g | awk '/\] \.debug_info/ { n++ } END { print n + 0 }'
1
$ gcc -o hello-plain hello.c
$ readelf -S -W hello-plain | awk '/\] \.debug_info/ { n++ } END { print n + 0 }'
0
```

`-g` and optimisation are independent: `gcc -g -O2` gives you an optimised program that a debugger can still map back to source lines, with the limitations above. Linux distributions build their packages like that and ship the debug information separately.

## What you learned

- `gcc` is a driver: `cpp` expands macros and includes (`-E`), `cc1` writes assembly (`-S`), `as` writes an object file (`-c`) and `ld` links (`gcc` with no stop option).
- A missing declaration is a compiler problem, a missing definition (`undefined reference`) is a linker problem, and `nm` shows `U` for symbols an object file still needs.
- Use `-Wall -Wextra`, and `-Werror` to make a build fail on warnings; some warnings only appear with optimisation on.
- `-O0` is for debugging, `-O2` and `-Os` for release, and `-Og` is the compromise. `-g` adds DWARF information without slowing the program down.
