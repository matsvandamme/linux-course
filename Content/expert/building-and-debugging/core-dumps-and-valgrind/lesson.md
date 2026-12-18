# Core dumps and memory errors

When a C program dies with `Segmentation fault`, the message tells you nothing about why. Two tools turn that into an answer. A **core dump** is a snapshot of the dead process, which you can examine afterwards with gdb as if you'd stopped it at the moment of the crash. **valgrind** is a different approach: it runs your program on a simulated processor and reports memory mistakes the moment they happen, including the ones that don't crash anything yet. In this lesson you'll use both.

## What a core dump is

Some signals, when they reach a process that doesn't handle them, make the kernel end it **and write a core dump**, a file with an image of the process's memory and registers at that moment. These are the signals whose default action is "core" in signal(7): among them `SIGSEGV` (invalid memory access), `SIGABRT` (what `abort()` and failed `assert()`s raise), `SIGBUS`, `SIGFPE`, `SIGILL` and `SIGQUIT`. Ordinary termination signals like `SIGTERM` don't produce one. With the core file and the program that created it, gdb can show you the stack, the variables and the memory: a **post-mortem** analysis.

### The size limit: ulimit -c

A core dump can be as big as the process was, so the kernel only writes one if the process's **core size limit** allows it. A shell has a soft limit and a hard limit, and the soft one is what applies. Distributions usually leave the soft limit at 0, which means **no core files**:

```console verify=output
$ ulimit -c
0
$ ulimit -H -c
unlimited
```

`ulimit -c unlimited` raises the soft limit, up to the hard limit, for the current shell and for everything that shell starts afterwards. It doesn't affect other terminals, and it vanishes when the shell exits. (Put it in `~/.bashrc` if you want it permanently.)

### Where the core file goes: core_pattern

The file name and location come from a kernel setting, `/proc/sys/kernel/core_pattern`:

```bash
cat /proc/sys/kernel/core_pattern
```

- If it holds a plain name or path, such as `core`, the kernel writes that file. A relative name means **the crashing process's current directory**. The pattern may contain `%` placeholders: `%p` is the process ID, `%e` the program name, `%t` a timestamp, `%s` the signal number. A pattern without `%p` gives the file `core`, overwritten by every crash, unless `/proc/sys/kernel/core_uses_pid` is non-zero.
- If it starts with `|`, the rest is a **program that receives the core on its standard input**. That's how Linux distributions with `systemd-coredump` do it: the pattern is something like `|/usr/lib/systemd/systemd-coredump %P %u %g %s %t %c %e`, the dumps are stored and indexed by systemd, and you list and open them with `coredumpctl list` and `coredumpctl debug` (or `coredumpctl dump … -o core` to get a plain file). Other systems pipe to crash-reporting helpers instead. This is why "I can't find the core file" is common on a desktop machine: it went somewhere else, and `core_pattern` tells you where.

> [!LIMITATION]
> `core_pattern` belongs to the **kernel**, and a container shares its kernel, here that of Docker Desktop's virtual machine. It's a system-wide setting, so you can't change it from inside the container, as this shows: `/proc/sys` is mounted read-only.

```console verify=output exit=1
$ echo 'core.%p' | sudo tee /proc/sys/kernel/core_pattern
tee: /proc/sys/kernel/core_pattern: Read-only file system
core.%p
```

In the lab image the pattern happens to be the plain name `core`, so a crash leaves a file called `core` in the program's directory, and the examples below use that. There's no `systemd-coredump` or `coredumpctl` here, and no systemd at all in this lab, so that part of the lesson is theory you can apply on your own machine. If your own Docker setup uses a different pattern, you can still follow along: gdb can write the core file itself (see *Other ways to get a core file*).

## Crash it, dump it, read it

`crash.c` in `~/lessons/core-dumps-and-valgrind/demo` walks a linked list but is called once with a `NULL` list. Build it with `-g`, raise the limit, and run it. The extra parentheses and `true` stop the shell from announcing `Segmentation fault (core dumped)`, which includes a process ID, so that the transcript stays stable; in a normal run you'd see the message:

```console verify=output
$ cd ~/lessons/core-dumps-and-valgrind/demo
$ gcc -g -O0 -o crash crash.c
$ rm -f core
$ ulimit -c unlimited
$ ( ./crash; true ) 2>/dev/null
$ file -b core | cut -d, -f1
ELF 64-bit LSB core file
```

A core file is an ELF file too, of type `CORE`, in which the memory of the process is stored as segments. Open it by giving gdb **the same executable** and the core file. It's essential that the program hasn't been rebuilt since: gdb uses it to find the code and the debugging information, and a core from an older build would point at the wrong lines.

```console verify=output
$ cd ~/lessons/core-dumps-and-valgrind/demo
$ tidy() { grep -v -e libthread_db -e randomization | sed -E 's/0x[0-9a-f]{3,}/0xADDR/g; s/LWP [0-9]+/LWP PID/'; }
$ DEBUGINFOD_URLS= gdb -q -batch -ex bt -ex 'frame 1' -ex 'info locals' ./crash core 2>&1 | tidy
[New LWP PID]
Core was generated by `./crash'.
Program terminated with signal SIGSEGV, Segmentation fault.
#0  0xADDR in last_value (n=0x0) at crash.c:9
9	    while (n->next)
#0  0xADDR in last_value (n=0x0) at crash.c:9
#1  0xADDR in main () at crash.c:17
#1  0xADDR in main () at crash.c:17
17	    fprintf(stderr, "last of nothing: %d\n", last_value(NULL));
only = {value = 1, next = 0x0}
```

Everything from the previous gdb lesson works on a core file, except running or stepping: there's no process, only a frozen picture. gdb says at once what happened (`terminated with signal SIGSEGV`), the stack shows the crash was in `last_value`, whose argument `n` is `0x0` (a null pointer), and `frame 1` and `info locals` show the caller, which passed it. You found the bug without running the program again, which is valuable when a crash only happens on a customer's machine, or once a week.

> [!TIP]
> Core files can contain passwords, keys and other private data from the process's memory. The kernel writes them readable by their owner only, but treat them like the secrets they might hold before attaching one to a bug report.

### Other ways to get a core file

You don't have to wait for a crash:

- **`kill -QUIT PID`**, or `kill -ABRT PID`, makes a *healthy but stuck* process dump core (if it hasn't installed a handler) and exit. That is a good way to get a picture of a hung program. Press `Ctrl-\` in the terminal to send `SIGQUIT` to the foreground program.
- **`gcore PID`** (a script that comes with gdb) takes a core of a running process **without killing it**, by attaching to it for a moment. It writes `core.PID`; with `-o NAME` it writes `NAME.PID` instead.
- **`generate-core-file [name]`** does the same from inside a gdb session, including one stopped at a crash. This is the method that always works, whatever `core_pattern` says, because gdb writes the file itself.

```console verify=output
$ cd ~/lessons/core-dumps-and-valgrind/demo
$ DEBUGINFOD_URLS= gdb -q -batch -ex run -ex 'generate-core-file saved.core' ./crash 2>&1 | grep -c 'Saved corefile saved.core'
1
$ sleep 300 &
$ gcore -o live $! >/dev/null 2>&1; ls live.* | wc -l; kill %1
1
```

(Attaching with `gcore` is allowed here for your own processes. See the previous lesson for the rules about `ptrace`, `CAP_SYS_PTRACE` and Yama.)

::exercise[post-mortem]

## valgrind: catching mistakes before they crash

Many memory errors don't crash on the spot. Reading one `int` past the end of a heap block usually just reads whatever is there; using memory after `free` often "works" until the allocator reuses it. They corrupt things silently, and the symptom turns up far away, later. **valgrind** with its default tool, **Memcheck**, finds them where they happen. It runs the program on a synthetic CPU, where it tracks, for every byte of memory, whether it has been allocated and whether it has been initialised. It's thorough rather than fast: the Valgrind quick-start guide says to expect a slowdown of 20 to 30 times. Compile with `-g` so that reports contain line numbers, and with `-O0` so they stay accurate.

`memdemo.c` in the demo folder contains four classic mistakes: reading past the end of an array (`a[4]` of a four-element block), reading after `free`, leaking a block and branching on an uninitialised variable. The valgrind report goes to stderr, and the program's own output to stdout, so the command below throws the program's output away. `-q` hides valgrind's banner. The `sed` filter strips the process ID prefix, addresses and the name of valgrind's own preload library, which differ per machine:

```console verify=output
$ cd ~/lessons/core-dumps-and-valgrind/demo
$ vg() { sed -E 's/^==[0-9]+== ?//; s/0x[0-9A-Fa-f]+: //; s/Address 0x[0-9a-f]+/Address ADDR/; s/ \(in \/usr\/libexec\/valgrind\/[^)]*\)//'; }
$ gcc -g -O0 -o memdemo memdemo.c
$ valgrind -q --leak-check=full ./memdemo 2>&1 >/dev/null | vg
Invalid read of size 4
   at main (memdemo.c:9)
 Address ADDR is 0 bytes after a block of size 16 alloc'd
   at malloc
   by main (memdemo.c:6)

Invalid read of size 4
   at main (memdemo.c:11)
 Address ADDR is 0 bytes inside a block of size 16 free'd
   at free
   by main (memdemo.c:10)
 Block was alloc'd at
   at malloc
   by main (memdemo.c:6)

Conditional jump or move depends on uninitialised value(s)
   at main (memdemo.c:15)

100 bytes in 1 blocks are definitely lost in loss record 1 of 1
   at malloc
   by main (memdemo.c:12)

```

How to read a report:

- The first line names the **kind of error**, and the next lines are the **stack** where it happened, innermost first (`at`, then `by` for each caller), with source lines because of `-g`.
- **Invalid read/write of size N** is an access to memory the program shouldn't touch. The `Address … is …` line says how it's related to a heap block, and that tells you the bug: *"0 bytes after a block of size 16"* is an off-by-one at the end of an array; *"inside a block … free'd"* is a **use after free**, and valgrind adds where the block was freed and where it was allocated.
- **Conditional jump or move depends on uninitialised value(s)**: the program made a decision using a value that was never set. Add `--track-origins=yes` to learn where the value came from (it's slower), such as `Uninitialised value was created by a stack allocation` and the function.
- The last entry is the **leak** report that `--leak-check=full` adds at exit. A normal run without it just counts the leaks.

### The four kinds of leak

The leak summary groups blocks that were still allocated when the program exited by whether a **pointer to them** could still be found (the Memcheck manual defines these):

| Kind | Meaning | Is it a bug? |
|---|---|---|
| **definitely lost** | no pointer to the block exists any more | yes: the pointer was overwritten or went out of scope without `free` |
| **indirectly lost** | the block is only pointed at by blocks that are themselves lost | yes, but fixing the *definitely lost* block that holds the pointer fixes these too |
| **possibly lost** | only an *interior* pointer (into the middle) to the block exists | probably, unless you deliberately keep such pointers |
| **still reachable** | a pointer exists at exit, such as a global | rarely a problem: the memory would be released at exit anyway. It shows what you didn't free. |

`--leak-check=full` lists each lost block with its allocation stack. `--show-leak-kinds=all` shows the reachable ones too. Only definite and possible leaks count as errors for the exit status unless you change `--errors-for-leak-kinds`.

::exercise[read-the-leak]

### valgrind in a build or test

By default valgrind exits with the program's own exit status, so a script can't tell a clean run from a run with errors. `--error-exitcode=N` makes valgrind exit with `N` if it reported any errors, which is how you use it in a test suite:

```console verify=output
$ cd ~/lessons/core-dumps-and-valgrind/demo
$ valgrind -q --error-exitcode=3 ./memdemo >/dev/null 2>&1; echo "exit status: $?"
exit status: 3
```

If you can recompile, gcc and clang's **AddressSanitizer** (`gcc -fsanitize=address -g`) finds most of the same errors with a much smaller slowdown (around 2 times), at the price of a rebuild. valgrind's strength is that it works on a program you didn't build specially, and that it spots uninitialised values.

::exercise[fix-the-memory-errors]

## What you learned

- A core dump is a snapshot of a process that died from a signal such as `SIGSEGV` or `SIGABRT`. It's only written if `ulimit -c` allows it, and where it goes depends on `core_pattern`: a file name (relative to the process's directory), or a `|helper` such as `systemd-coredump`, read with `coredumpctl`.
- `gdb PROGRAM core` shows the stack and variables at the moment of the crash. The program must be the same build, compiled with `-g`.
- In this container the kernel's `core_pattern` is read-only and set to `core`. Where that doesn't give you a file, `generate-core-file` in gdb and `gcore PID` do.
- valgrind Memcheck reports invalid reads and writes, use after free, uninitialised values and leaks, with the stack of each, and `--error-exitcode` turns them into a failing status for scripts.
- Leaks come in four kinds. *Definitely lost* and *indirectly lost* are real bugs, while *still reachable* usually isn't.
