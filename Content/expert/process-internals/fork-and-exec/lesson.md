# fork, exec and wait

Every command you have ever typed started the same way: a process copied itself, the copy turned into another program, and the original waited for it to finish. Unix splits process creation into three separate system calls, **fork**, **exec** and **wait**, and that split explains a surprising amount: why a shell can redirect output before a program starts, why `cd` has to be a builtin, and where exit statuses like 137 come from. In this lesson you'll write the three calls yourself in C and then watch bash make them with `strace`.

## Three system calls, three jobs

- **`fork()`** creates a new process by duplicating the caller. Afterwards there are two processes running the same program at the same point: the **parent** and the **child**. `fork()` returns twice, once in each: the child gets 0, the parent gets the child's PID (or -1 if it failed).
- **`execve()`** replaces the program running in the *current* process with a new one, loaded from a file. The PID stays the same; the code, data, heap and stack are thrown away and rebuilt for the new program. If it succeeds it never returns, because the code that called it is gone. The C library's `execvp()` is a friendlier front end that searches `PATH` for the program and then calls `execve()`.
- **`wait()`** and **`waitpid()`** make the parent sleep until a child changes state, typically until it ends, and hand back the child's **wait status**.

Keeping fork and exec apart is the clever part. Between the two calls, the child is still running the parent's code, so it can rearrange its own environment first: open or close files, redirect output, change directory, drop privileges. When a shell runs `ls > out.txt`, the child opens `out.txt` as its standard output and only *then* execs `ls`; `ls` never knows. And it's also why `cd` must be built into the shell: a child that changed its directory would change only its own.

### Copy-on-write

Duplicating a process sounds expensive, but `fork()` doesn't copy memory. The kernel gives the child new page tables that point at the *same* physical pages as the parent's, marked read-only. Only when either process writes to a page does the kernel make a private copy of that one page. This is **copy-on-write**: as fork(2) puts it, the only cost is duplicating the page tables and creating the new task structure. That's what makes the usual pattern cheap: the child almost always calls exec straight away, which discards the whole address space anyway.

What the child does *not* inherit is listed in fork(2): it gets its own PID, its PPID is the parent's PID, its pending signals and timers are empty, and its CPU-time counters start at zero. Open files, the current directory, the environment and signal dispositions are all inherited.

## Writing it in C

Your lesson folder contains `forkdemo.c`, a complete fork–exec–wait program. Open it with `less` or your editor and read it. The child runs `sh -c "exit 3"`, and the parent prints what `waitpid()` reported. Compile and run it:

```console verify=output
$ cd ~/lessons/fork-and-exec
$ gcc -Wall -o forkdemo forkdemo.c
$ ./forkdemo
raw wait status: 0x0300
child exited with status 3
```

`gcc -Wall -o forkdemo forkdemo.c` compiles the source into the program `forkdemo`; `-Wall` turns on the useful warnings.

Notice the `_exit(127)` after `execvp()` in the source. If exec fails, the child is still running a copy of the *parent's* program. Without that line, it would carry on into the parent's code and you'd suddenly have two parents. 127 is the conventional status for "command not found"; it's what your shell reports too.

### Decoding the wait status

The integer that `waitpid()` fills in is not the exit status itself; it's a packed value. You should never pick it apart by hand, because its layout is an implementation detail; wait(2) gives you macros:

| Macro | Meaning |
|---|---|
| `WIFEXITED(s)` | True if the child ended normally: `exit()`, `_exit()` or returning from `main()` |
| `WEXITSTATUS(s)` | The exit status: only the **least significant 8 bits** of the value the child passed to `exit()` |
| `WIFSIGNALED(s)` | True if a signal killed the child |
| `WTERMSIG(s)` | Which signal |
| `WCOREDUMP(s)` | Whether it left a core dump (only meaningful if `WIFSIGNALED`) |

On Linux the exit status sits in the second byte, which is why 3 showed up as `0x0300`. Make the child kill itself instead and the picture changes:

```console verify=output
$ cd ~/lessons/fork-and-exec
$ sed 's/exit 3/kill -KILL $$/' forkdemo.c > killdemo.c
$ gcc -Wall -o killdemo killdemo.c
$ ./killdemo
raw wait status: 0x0009
child was killed by signal 9
```

`sed` copied the program with one change: the child's shell now sends `SIGKILL` to itself (`$$` is the shell's own PID).

### Exit statuses in the shell

A shell has to squeeze both cases into one number, `$?`. It reports a normal exit as the status itself (0 to 255) and a death by signal *n* as **128 + *n***. Because only 8 bits survive, an exit value of 300 arrives as 300 mod 256:

```console verify=output
$ bash -c 'exit 300'; echo "status $?"
status 44
$ bash -c 'sleep 100 & kill -KILL $!; wait $!; echo "status $?"' 2>/dev/null
status 137
```

In the second line, `$!` is the PID of the background `sleep`, and bash's `wait` builtin is a `waitpid()` on it. 137 is 128 + 9: killed by `SIGKILL`. (`2>/dev/null` hides bash's own `Killed` notice, which includes a PID.) The 128 + *n* convention means a script can't tell "exited with 137" from "killed by signal 9"; a C program with `WIFSIGNALED` can.

::exercise[write-a-launcher]

## Watching bash with strace

`strace` runs a program and prints every system call it makes. Three options make it useful here:

- `-f` follows children: without it you'd only see the first process;
- `-e trace=process` shows only the process-management calls: fork and clone, exec, wait, exit (the current strace manual spells the set `%process` and calls the bare name deprecated; both work here);
- `-o file` writes the trace to a file instead of mixing it into the terminal, and `-qq` drops the "attached" and "exited" chatter.

Run it on a shell executing a two-command pipeline:

```bash
strace -f -e trace=process bash -c 'ls / | wc -l'
```

The details (PIDs, addresses) differ every time, but the story is always the same:

1. `execve("/usr/bin/bash", ["bash", "-c", "ls / | wc -l"], …)`: strace starts bash.
2. Two lines of `clone(child_stack=NULL, flags=CLONE_CHILD_CLEARTID|CLONE_CHILD_SETTID|SIGCHLD, …) = PID`. That's `fork()`: since glibc 2.3.3, the `fork()` function calls the more general `clone()` system call with flags that mean "an ordinary new process" (fork(2), section *C library/kernel differences*).
3. Lines starting `[pid N]` come from the children: one `execve("/usr/bin/ls", …)`, one `execve("/usr/bin/wc", …)`.
4. bash calls `wait4(-1, …)` and strace decodes the returned status for you: `[{WIFEXITED(s) && WEXITSTATUS(s) == 0}]`, the same macros as in C.
5. Each process ends with `exit_group(0)`. When calls from several processes overlap, strace splits a line into `<unfinished ...>` and a later `<... wait4 resumed>`.

Writing the trace to a file lets you count what happened:

```console verify=output
$ cd ~/lessons/fork-and-exec
$ strace -f -qq -e trace=process -o pipe.trace bash -c 'ls / | wc -l' >/dev/null
$ grep -o -E 'execve\("[^"]*"|clone3?\(' pipe.trace | sort | uniq -c
      2 clone(
      1 execve("/usr/bin/bash"
      1 execve("/usr/bin/ls"
      1 execve("/usr/bin/wc"
```

Two forks and three execs: one child per command in the pipeline. Now give bash a single command:

```console verify=output
$ cd ~/lessons/fork-and-exec
$ strace -f -qq -e trace=process -o one.trace bash -c 'ls /' >/dev/null
$ grep -o -E 'execve\("[^"]*"|clone3?\(' one.trace
execve("/usr/bin/bash"
execve("/usr/bin/ls"
```

No `clone` at all. When `bash -c` is given a single simple command, bash skips the fork and execs `ls` directly in its own process: there's nothing left for the shell to do afterwards, so there's no point in waiting. The `exec` builtin asks for the same thing explicitly, and you can prove the PID survives:

```console verify=output
$ bash -c 'mine=$$; exec bash -c "[ \$\$ -eq $mine ] && echo same PID after exec"'
same PID after exec
```

> [!LIMITATION]
> `strace` uses the kernel's `ptrace` interface. Here you can trace your own processes, including ones you didn't start from strace (`strace -p PID`), because this kernel has no Yama security module restricting that. But `sudo strace -p` on one of your processes fails with `Operation not permitted`: root in this container lacks `CAP_SYS_PTRACE`, which is required to trace another user's processes. On a stock Ubuntu machine, `/etc/sysctl.d/10-ptrace.conf` (shipped in this image too) sets Yama's `kernel.yama.ptrace_scope` to 1, which stops ordinary users from attaching to anything but their own descendants; this kernel simply has no Yama for it to configure.

::exercise[count-the-children]

## What you learned

- `fork()` duplicates the caller using copy-on-write, `execve()` replaces the program but keeps the PID, and `wait()`/`waitpid()` collect the child's status.
- The gap between fork and exec is where a shell sets up redirections and pipes for the child.
- The wait status is decoded with `WIFEXITED`/`WEXITSTATUS` and `WIFSIGNALED`/`WTERMSIG`; the shell folds it into `$?` as 0–255 or 128 + signal.
- `strace -f -e trace=process` shows the real calls: glibc's `fork()` is `clone(…SIGCHLD…)`, and bash skips the fork for the last command of `bash -c`.
