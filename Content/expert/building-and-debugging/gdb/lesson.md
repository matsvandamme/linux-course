# Debugging with gdb

A `printf` in the middle of a program answers one question, and then you recompile to ask the next. A **debugger** lets you stop a running program wherever you like, look at everything in it, and step forward a line at a time, all without changing the program. On Linux the debugger is **gdb**, the GNU debugger. This lesson teaches the commands you'll use a hundred times, and how to run gdb non-interactively so that it works in scripts too.

## Prepare the program: -g and -O0

gdb can only show you source lines and variable names if the program carries **debugging information**, which `gcc -g` records. And gdb is at its clearest with `-O0` (no optimisation), where the code matches your source line by line; with `-O2` you get `<optimized out>` and lines that jump around. Your lesson folder `~/lessons/gdb/demo` has a small program, `demo.c`: an order of three items, a function that totals one line, and one that totals the order.

```console verify=output
$ cd ~/lessons/gdb/demo
$ gcc -g -O0 -Wall -Wextra -o demo demo.c
$ ./demo
total: 76
```

Start gdb on the program with `gdb ./demo`. You get a prompt, `(gdb)`, and the program isn't running yet. The interactive commands, which you'll use below, are the same ones you give with `-ex`, so this lesson uses `gdb -batch -ex '…'`: gdb runs the commands in order and exits, which is perfect for a lesson (and for scripts and bug reports). Two things clutter that output, and you can safely ignore both:

- **debuginfod.** Ubuntu sets `DEBUGINFOD_URLS`, so gdb offers to download debugging symbols for system libraries the first time you run it. Writing `DEBUGINFOD_URLS=` in front of the command skips that. You can make the choice permanent with the line `set debuginfod enabled off` in `~/.config/gdb/gdbinit`.
- **Addresses and thread messages.** Addresses differ per machine and per run, and a line about `libthread_db` is printed when a program starts. The commands below filter both out with `grep` and `sed`, and replace each address by `0xADDR`. In your own terminal you'd leave the filter off.

Each block below begins by defining the little `tidy` function that does the filtering.

```console verify=output
$ cd ~/lessons/gdb/demo
$ tidy() { grep -v -e libthread_db -e randomization | sed -E 's/0x[0-9a-f]+/0xADDR/g; s/process [0-9]+/process PID/'; }
$ DEBUGINFOD_URLS= gdb -q -batch -ex 'list order_total' -ex 'ptype struct item' ./demo 2>&1 | tidy
9	static int line_total(const struct item *it) {
10	    int total = it->qty * it->price;
11	    return total;
12	}
13	
14	static int order_total(const struct item *items, int n) {
15	    int sum = 0;
16	    for (int i = 0; i < n; i++) {
17	        sum += line_total(&items[i]);
18	    }
type = struct item {
    const char *name;
    int qty;
    int price;
}
```

`-q` skips gdb's start-up banner, and `-batch` exits after the last command. `list` prints source around a function and `ptype` shows the definition of a type: gdb knows your types, because `-g` recorded them.

## Breakpoints, running, and stepping

A **breakpoint** stops the program when it reaches a place. The core commands:

| Command | Short | What it does |
|---|---|---|
| `break FUNC` or `break FILE:LINE` | `b` | stop when execution reaches it |
| `run [ARGS]` | `r` | start the program; stops at the first breakpoint, or runs to the end |
| `continue` | `c` | go on until the next breakpoint |
| `next` | `n` | run one source line, **stepping over** function calls |
| `step` | `s` | run one source line, **stepping into** a called function |
| `finish` | | run until the current function returns, and print its return value |
| `bt` | `backtrace` | print the call stack: how did we get here? |
| `info locals`, `info args` | | print the local variables or arguments of the current frame |
| `print EXPR` | `p` | evaluate and print any C expression |

Stop at `order_total`, step two lines, then step *into* `line_total` and ask for the stack:

```console verify=output
$ cd ~/lessons/gdb/demo
$ tidy() { grep -v -e libthread_db -e randomization | sed -E 's/0x[0-9a-f]+/0xADDR/g; s/process [0-9]+/process PID/'; }
$ DEBUGINFOD_URLS= gdb -q -batch -ex 'break order_total' -ex run -ex next -ex next -ex step -ex bt -ex 'info locals' -ex finish -ex finish ./demo 2>&1 | tidy
Breakpoint 1 at 0xADDR: file demo.c, line 15.

Breakpoint 1, order_total (items=0xADDR, n=3) at demo.c:15
15	    int sum = 0;
16	    for (int i = 0; i < n; i++) {
17	        sum += line_total(&items[i]);
line_total (it=0xADDR) at demo.c:10
10	    int total = it->qty * it->price;
#0  line_total (it=0xADDR) at demo.c:10
#1  0xADDR in order_total (items=0xADDR, n=3) at demo.c:17
#2  0xADDR in main () at demo.c:24
total = 0
0xADDR in order_total (items=0xADDR, n=3) at demo.c:17
17	        sum += line_total(&items[i]);
Value returned is $1 = 6
0xADDR in main () at demo.c:24
24	    int total = order_total(cart, 3);
Value returned is $2 = 76
```

Read it from the top:

- gdb puts the breakpoint at line 15 of `order_total`, **after** the function's set-up code, so the arguments are valid.
- `run` stops there. The line shown, `15 int sum = 0;`, is the line that is **about to run**, not the one that ran.
- `next` twice moves to line 17, where `line_total` is called. `step` goes into it.
- `bt` shows the **call stack**: frame `#0` is where you are, `#1` is its caller (with the line of the call), and so on up to `main`. The addresses in front of the callers are return addresses.
- `info locals` shows `total = 0`: in `line_total`, at its first line, `total` hasn't been assigned yet. Uninitialised variables show whatever was on the stack. Here it happens to be zero.
- `finish` returns to the caller and prints `Value returned`: `6` is the cost of the first line (3 pens at 2), then, with the second `finish`, `76` for the whole order.

Each `$n` in the output is a **value history** entry. `print $1` or `print $1 * 2` uses it later.

### Handy shortcuts

You may press the Enter key in gdb to repeat the last command, and most commands have short forms: `b`, `r`, `c`, `n`, `s`, `bt`, `p`. Tab completes names. `Ctrl-C` stops a running program and returns to the prompt. `quit` leaves gdb, and kills the program if it's still running.

## Looking at data

`print` evaluates any C expression, with the program's variables, types and functions. Add a format letter after a slash for numbers (`print/x` for hexadecimal, `print/t` for binary), `@` to treat memory as an array (`print items[0]@3` for three elements), and `x` to examine raw memory (`x/s` a string, `x/4dw` four 32-bit decimal words). A **conditional breakpoint** stops only when an expression is true, which is how you stop on the one item out of a million that matters:

```console verify=output
$ cd ~/lessons/gdb/demo
$ tidy() { grep -v -e libthread_db -e randomization | sed -E 's/0x[0-9a-f]+/0xADDR/g; s/process [0-9]+/process PID/'; }
$ DEBUGINFOD_URLS= gdb -q -batch -ex 'break line_total if it->qty == 2' -ex 'info breakpoints' -ex run -ex 'print it->name' -ex 'print *it' -ex 'print/x it->price' -ex up -ex 'print items[0]@3' ./demo 2>&1 | tidy
Breakpoint 1 at 0xADDR: file demo.c, line 10.
Num     Type           Disp Enb Address            What
1       breakpoint     keep y   0xADDR in line_total at demo.c:10
	stop only if it->qty == 2

Breakpoint 1, line_total (it=0xADDR) at demo.c:10
10	    int total = it->qty * it->price;
$1 = 0xADDR "book"
$2 = {name = 0xADDR "book", qty = 2, price = 15}
$3 = 0xADDR
#1  0xADDR in order_total (items=0xADDR, n=3) at demo.c:17
17	        sum += line_total(&items[i]);
$4 = {{name = 0xADDR "pen", qty = 3, price = 2}, {name = 0xADDR "book", qty = 2, price = 15}, {name = 0xADDR "lamp", qty = 1, price = 40}}
```

Notice that gdb skipped the first call (3 pens) and stopped on the second. `print *it` dereferences the pointer and shows the whole struct. (`$3` is the price 15 in hexadecimal, `0xf`; the filter turned it into `0xADDR`, like the real addresses.) `up` selects the caller's frame, frame 1, so that its variables, such as `items`, can be printed: `up`, `down` and `frame N` move around the stack, and the current frame decides what `print` and `info locals` can see.

## Watching things change

Sometimes the question isn't "what is it now?" but "**who changed it?**". A **watchpoint** stops the program as soon as an expression's value changes. gdb tells you the old and new value and stops on the statement that did the write:

```console verify=output
$ cd ~/lessons/gdb/demo
$ tidy() { grep -v -e libthread_db -e randomization | sed -E 's/0x[0-9a-f]+/0xADDR/g; s/process [0-9]+/process PID/'; }
$ DEBUGINFOD_URLS= gdb -q -batch -ex 'break order_total' -ex run -ex 'watch sum' -ex continue -ex continue ./demo 2>&1 | tidy
Breakpoint 1 at 0xADDR: file demo.c, line 15.

Breakpoint 1, order_total (items=0xADDR, n=3) at demo.c:15
15	    int sum = 0;
Hardware watchpoint 2: sum

Hardware watchpoint 2: sum

Old value = 0
New value = 6
order_total (items=0xADDR, n=3) at demo.c:16
16	    for (int i = 0; i < n; i++) {

Hardware watchpoint 2: sum

Old value = 6
New value = 36
order_total (items=0xADDR, n=3) at demo.c:16
16	    for (int i = 0; i < n; i++) {
```

"Hardware" means the processor itself watches the address, so the program doesn't slow down. (Line 15, `int sum = 0`, didn't trigger the watchpoint, because the stack slot already held `0` and only a *change* of value counts. If your run had some other leftover value there, you'd see one extra stop for that initialisation.) Watch a local variable and gdb removes the watchpoint on its own when the function returns. `display EXPR` is related: it prints an expression **every time** the program stops, such as `display sum` after a `next`. `info breakpoints` lists breakpoints and watchpoints, `info display` the displays, and `delete N` removes a breakpoint or watchpoint.

::exercise[inspect-at-breakpoint]

## Scripting gdb

Anything you type at the prompt can go in a **command file**, read with `gdb -x file`. The most useful trick is attaching commands to a breakpoint, to print what you need and carry on, a printf you never have to compile in. `demo/trace.gdb` does that for `line_total`:

```console verify=output
$ cd ~/lessons/gdb/demo
$ tidy() { grep -v -e libthread_db -e randomization | sed -E 's/0x[0-9a-f]+/0xADDR/g; s/process [0-9]+/process PID/'; }
$ cat trace.gdb
set pagination off
break line_total
commands
  silent
  printf "line_total: %s x %d\n", it->name, it->qty
  continue
end
run
$ DEBUGINFOD_URLS= gdb -q -batch -x trace.gdb ./demo 2>&1 | tidy
Breakpoint 1 at 0xADDR: file demo.c, line 10.
line_total: pen x 3
line_total: book x 2
line_total: lamp x 1
total: 76
[Inferior 1 (process PID) exited normally]
```

`silent` suppresses gdb's usual "Breakpoint hit" message for this breakpoint, `printf` is gdb's own, and `continue` at the end makes the program go on by itself. Without `-batch`, a program that exits leaves you at the prompt; with it, gdb quits after the last command. Debugging a program that needs arguments: `gdb --args ./prog arg1 arg2`, or `run arg1 arg2` at the prompt. A program that reads stdin takes `run < input.txt`.

## Attaching, and what the container allows

gdb can also attach to a process that's already running: `gdb -p PID`. The kernel decides who may do that:

```bash
sleep 300 &
gdb -q -batch -ex bt -p $!
```

In this course's container, attaching to **your own** processes works. Two things to know about permissions on a real system:

- On a default Ubuntu installation the Yama security module's `/proc/sys/kernel/yama/ptrace_scope` is `1`, which lets a process attach only to its own **descendants**. Attaching to an unrelated process of the same user then fails with `Operation not permitted` unless you start it from gdb, or use `sudo`. This container has no Yama (the file doesn't exist), so same-user attaching just works.
- Root in a container is *not* all-powerful: `sudo gdb -p` on another user's process fails here too, because Docker doesn't give the container the `CAP_SYS_PTRACE` capability. Debugging a program you start yourself under gdb needs neither.

> [!LIMITATION]
> **ASLR can't be switched off here.** The kernel normally loads a program, its libraries and its stack at random addresses (*address space layout randomisation*), and the setting is in `/proc/sys/kernel/randomize_va_space`; `2` means full randomisation. To make addresses repeatable while debugging, gdb turns randomisation off for programs it starts, using the `personality()` system call. Docker's default security profile blocks that call, so in this container gdb warns and carries on with ASLR **on**:

```console verify=output
$ cd ~/lessons/gdb/demo
$ cat /proc/sys/kernel/randomize_va_space
2
$ DEBUGINFOD_URLS= gdb -q -batch -ex run ./demo 2>&1 | grep -i randomization
warning: Error disabling address space randomization: Operation not permitted
$ for i in 1 2; do DEBUGINFOD_URLS= gdb -q -batch -ex 'break main' -ex run -ex 'print $sp' ./demo 2>&1 | grep '^\$1'; done | sort -u | wc -l
2
```

That last command prints the stack pointer at `main` in two separate runs. Two different values (`2` distinct lines) show that the addresses changed between runs. On your own Linux machine with gdb's default, both would show the same value. It matters for you in two ways: don't write down an address from one run and expect it to be the same in the next, and a warning at the top of every `run` is expected. You can silence it with `set disable-randomization off`. Everything in this lesson works anyway, because gdb names things by function, line and variable, not by address.

::exercise[find-the-crash]

## What you learned

- Compile with `-g -O0` to debug; gdb then knows your source lines, variables and types. `gdb -batch -ex …` and `gdb -x script.gdb` run it without a prompt.
- `break`, `run`, `next`, `step`, `finish`, `continue` control execution; `bt`, `frame`/`up`/`down`, `info locals`, `info args` and `print` show where you are and what you have.
- Conditional breakpoints (`break f if x == 2`), `ignore`, watchpoints (`watch var`) and `commands` let you stop on exactly the interesting moment, or print without stopping.
- A segmentation fault shows up in gdb as `SIGSEGV` with the crashing line, and `bt` shows how the program got there; the bug is usually in the *caller's* assumption, such as a `NULL` that was never checked.
- In this container gdb can debug your own programs and processes, but ASLR can't be disabled and `CAP_SYS_PTRACE` is absent.
