# ELF files and linking

Every program on a Linux system, every object file your compiler writes and every shared library is the same kind of file: an **ELF** file (the *Executable and Linkable Format*). When you run `./prog`, the kernel reads its ELF headers to learn what to map into memory, and the dynamic linker reads its dynamic section to learn which libraries to load. When a build fails with `undefined reference`, the linker is complaining about the symbol tables of two ELF files. This lesson teaches you to read those files with the standard tools, so that "the linker says no" and "the loader says no" stop being mysterious.

## One format, three kinds of file

ELF comes in three flavours, which `readelf -h` reports as the **Type**:

| Type | What it is | Example |
|---|---|---|
| `REL` (relocatable) | an object file: code and data whose addresses aren't final | `prog.o` |
| `EXEC` or `DYN` (position-independent executable) | a program the kernel can run | `/bin/ls` |
| `DYN` (shared object) | a shared library | `libc.so.6` |

Ubuntu builds programs as PIE (*position-independent executables*), which is why a program's type is `DYN` too. Your lesson folder, `~/lessons/elf-and-linking/demo`, has a small program `prog.c` to dissect.

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ gcc -c prog.c
$ gcc -o prog prog.o
$ readelf -h prog | grep -E 'Class|Type'
  Class:                             ELF64
  Type:                              DYN (Position-Independent Executable file)
```

The rest of the ELF header says which machine the code is for and where execution starts, so the same tool shows you ARM64 on an Apple-silicon Mac and x86-64 on an Intel one.

### Sections and segments: two views of one file

An ELF file has two tables that describe its contents, for two different readers:

- **Sections** are the linker's view. Each section has a name and holds one kind of thing: `.text` is machine code, `.rodata` read-only constants (such as string literals), `.data` initialised global variables, and `.bss` variables that start as zeros. `.bss` takes no space in the file, since there's nothing to store, only a size.
- **Segments** (program headers) are the loader's view. A segment says "map this range of the file at this address with these permissions": typically one read-and-execute `LOAD` for the code and read-only data, and one read-write `LOAD` for `.data` and `.bss`. The `INTERP` segment names the dynamic linker, and `DYNAMIC` points to the dynamic section. Many sections can fall into one segment.

That also explains why `strip` can delete things freely: the symbol table and debugging sections aren't part of any loaded segment.

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ readelf -S -W prog.o | grep -oE '\] \.(text|data|bss|rodata) '
] .text 
] .data 
] .bss 
] .rodata 
$ readelf -l -W prog | awk '$1 == "INTERP" || $1 == "DYNAMIC" { print $1 }'
INTERP
DYNAMIC
```

(`-S` lists the sections, `-l` the segments, and `-W` keeps each entry on one line.)

## Symbols

The **symbol table** maps names to places. The linker connects an undefined symbol in one file to a definition in another. `nm` lists the table. Open `prog.c` and compare: it has a function that's visible to other files (`api`), one that isn't (`static hidden`), an initialised global, an uninitialised global, a constant, and two calls into the C library.

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ nm prog.o | awk '{ print $(NF-1), $NF }'
T api
U getenv
t hidden
D initialised
R limit
T main
U printf
B zeroed
```

The letter is the symbol's kind. **An uppercase letter means the symbol is global (visible to other files); lowercase means local to this file.**

| Letter | Meaning | In `prog.c` |
|---|---|---|
| `T` / `t` | code in the text section | `api`, `main`; local `hidden` |
| `D` / `d` | initialised data | `initialised` |
| `B` / `b` | uninitialised data (`.bss`) | `zeroed` |
| `R` / `r` | read-only data | `limit` |
| `U` | **undefined**: used here, defined elsewhere | `getenv`, `printf` |
| `W` / `V` | weak symbol: may be overridden | |

(`nm` sorts by name. The addresses it prints in front are offsets within each section, and depend on your processor, so the commands above cut them off.) Useful options: `-u` shows only undefined symbols, `-g` only global ones, `-C` demangles C++ names, and `-D` reads the **dynamic** symbol table of a program or library instead of the full one. Programs also have that table separately, and `strip` removes the full one but not the dynamic one, because the dynamic linker needs it:

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ cp prog prog-stripped && strip prog-stripped
$ nm prog-stripped 2>&1
nm: prog-stripped: no symbols
$ nm -D prog-stripped | sed 's/@.*//' | grep -E 'getenv|printf'
                 U getenv
                 U printf
```

(Without `sed`, `nm -D` appends the version of the symbol, such as `printf@GLIBC_2.2.5`; the version number depends on the processor architecture too.)

The two `U` symbols are the whole reason a linking step exists: `prog.o` can't run until something provides `getenv` and `printf`.

### Relocations

How does the object file say "put the address of `getenv` here"? In a **relocation**: an entry that names a symbol and the place in the code or data that must be patched once the symbol's address is known. The linker applies the relocations of static linking. The dynamic linker applies the leftover ones at load time. `readelf -r` lists them; the type names, like `R_AARCH64_CALL26` or `R_X86_64_PLT32`, belong to the processor, but the symbols they refer to don't:

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ readelf -r -W prog.o | awk '$5 ~ /getenv|printf/ { print $5 }' | sort -u
getenv
printf
```

This is also why a `.o` file is called *relocatable*, and why disassembling one shows calls to nowhere in particular: the call instruction is still waiting for its relocation to be resolved.

```bash
objdump -d prog.o
```

`objdump -d` disassembles the code sections, and `objdump -x` prints every header, like several `readelf` runs in one. The instructions are, again, those of your processor. Names of the functions in the file are stable, though:

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ objdump -d prog.o | awk '/^[0-9a-f]+ </ { print $2 }'
<hidden>:
<api>:
<main>:
```

::exercise[undefined-symbols]

## Linking: static and dynamic

At the end of the link step, every `U` must have been matched, either with a definition from another object file or archive (**static linking**: the code is copied into your program), or with a promise that a shared library will provide it at run time (**dynamic linking**: only the library's name is recorded).

Build the second kind. The demo folder has `shape.c`, a one-function library, and `main.c`, which calls it:

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ gcc -shared -fPIC -Wl,-soname,libshape.so.1 -o libshape.so.1 shape.c
$ ln -sf libshape.so.1 libshape.so
$ gcc -o area main.c -L. -lshape -Wl,-rpath,'$ORIGIN'
$ ./area
area 36
```

`-Wl,-rpath,'$ORIGIN'` passes `-rpath` to the linker, which stores a search directory in the program. `$ORIGIN` is a placeholder the dynamic linker replaces by the directory of the program itself, so the program finds its library next to it, wherever you move the pair. (The quotes keep the shell from expanding `$ORIGIN` as a variable.) The earlier lesson on shared libraries showed the two other ways of making a library findable. The difference between those and this one is that the information lives **in the program's own file**, in its dynamic section.

### The dynamic section

`readelf -d` prints it. The entries of interest:

- `NEEDED`: the **soname** of a library that must be loaded. These are only names; the path is found at run time.
- `RUNPATH`: directories to search for those libraries (the older `RPATH` does the same but takes priority over `LD_LIBRARY_PATH`; gcc on Ubuntu writes `RUNPATH`).
- `SONAME`: in a library, the name it goes by.

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ readelf -d area | grep -E 'NEEDED|RUNPATH'
 0x0000000000000001 (NEEDED)             Shared library: [libshape.so.1]
 0x0000000000000001 (NEEDED)             Shared library: [libc.so.6]
 0x000000000000001d (RUNPATH)            Library runpath: [$ORIGIN]
```

### How the loader finds the libraries

When the program starts, the kernel maps it and the program interpreter named in the `INTERP` segment, `ld.so`, which does the rest. For each `NEEDED` name, it searches: the program's `RPATH` (if there's no `RUNPATH`), then `LD_LIBRARY_PATH`, then the program's `RUNPATH`, then `/etc/ld.so.cache`, then `/lib` and `/usr/lib`. You can watch the search with `LD_DEBUG=libs`, one of the dynamic linker's debugging switches (`LD_DEBUG=help` lists the others). Each line starts with the process ID, so the command below cleans that up:

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ LD_DEBUG=libs ./area 2>&1 | sed -E 's/^ *[0-9]+:[[:space:]]*//; s/[[:space:]]+/ /g' | grep -A2 'find library=libshape'
find library=libshape.so.1 [0]; searching
search path=/home/learner/lessons/elf-and-linking/demo (RUNPATH from file ./area)
trying file=/home/learner/lessons/elf-and-linking/demo/libshape.so.1
```

`ldd` runs the same machinery and prints the result: every library, including the libraries of libraries, and where each was found (or `not found`):

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ ldd $PWD/area | grep shape | sed 's/ (0x.*//'
	libshape.so.1 => /home/learner/lessons/elf-and-linking/demo/libshape.so.1
```

> [!WARNING]
> `ldd` can **execute the program** it's asked about, on some systems and with some kinds of ELF interpreter, so never run it on a file you don't trust. The man page's recommendation for unknown binaries is `objdump -p file | grep NEEDED`, or `readelf -d`. They only read the file, but they show direct dependencies only, not libraries of libraries.

::exercise[dynamic-section]

### PLT and GOT, in concept

The code in a shared library can be loaded at any address, and so can your PIE program, so a call to `printf` can't contain `printf`'s final address. Two small tables solve that. The **GOT** (global offset table) is a table of pointers that the dynamic linker fills in with the real addresses. The **PLT** (procedure linkage table) holds tiny stubs: your code calls the stub, and the stub jumps through the matching GOT entry. With *lazy binding*, the entry first points back into the dynamic linker, which finds the function the first time it's called and patches the GOT, so a program doesn't pay for functions it never calls. (Ubuntu builds programs with immediate binding, `-z now`, so those entries are resolved at startup, for security reasons.) The sections are visible in the file:

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ readelf -S -W area | awk '$2 == ".plt" || $2 == ".got" { print $2 }'
.plt
.got
```

`readelf -r area` lists the relocations that fill the table, one per imported function.

### Static linking

`gcc -static` links everything, including the C library code the program uses, into one file. There's no `INTERP`, no `NEEDED` and no dynamic section; the program doesn't need `ld.so` at all.

```console verify=output
$ cd ~/lessons/elf-and-linking/demo
$ gcc -static -o area-static main.c shape.c
$ file -b area-static | grep -o 'statically linked'
statically linked
$ readelf -d area-static | awk '/NEEDED/ { n++ } END { print n + 0, "NEEDED entries" }'
0 NEEDED entries
$ [ "$(stat -c %s area-static)" -gt "$(stat -c %s area)" ] && echo "the static program is bigger"
the static program is bigger
```

Trade-offs, in short:

| | Dynamic (default) | Static |
|---|---|---|
| File size | small | much larger (the library code is copied in) |
| Library security fixes | all programs get them when the library package is updated | only after you rebuild every program |
| Memory | library pages shared by all programs | each program has its own copy |
| Deployment | needs the right libraries on the target | one file runs anywhere with the same kernel and CPU type |

Static linking is therefore common for tools that must run in minimal containers or rescue environments. For code that uses name resolution or user lookups, the C library may still load shared pieces at run time even in a "static" program, which is why vendors document these cases.

::exercise[go-static]

## What you learned

- ELF is the file format of objects, programs and libraries. **Sections** (`.text`, `.data`, `.bss`, `.rodata`) are the linker's view; **segments** are what the kernel and loader map into memory.
- `nm` shows symbol types: `T` code, `D` data, `B` bss, `R` read-only, `U` undefined; lowercase means local. A linker error `undefined reference` means a `U` symbol that nothing defined.
- Relocations are the patch list that connects those symbols once addresses are known; the PLT and GOT do the same at run time for shared libraries.
- `readelf -d` shows `NEEDED`, `SONAME` and `RUNPATH`; `ldd` and `LD_DEBUG=libs` show how `ld.so` resolved them. `ldd` may run the program, so don't use it on untrusted files.
- Dynamic linking gives small files and shared security updates; `-static` gives one self-contained but larger file.
