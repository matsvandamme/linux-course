# Signals, zombies and orphans

In the Intermediate processes module you sent signals and watched processes react. This lesson looks at the machinery the kernel keeps for every process: what it does with each signal, which signals are held back, which are waiting to be delivered, and how all of that shows up in `/proc`. Along the way you'll see why zombies appear, why a buggy parent can collect only some of them, and what happens to children whose parent dies first.

## Dispositions: what a process does with a signal

For every signal, a process has a **disposition**, one of three:

- **default** (`SIG_DFL`): the action listed in signal(7): terminate, terminate with a core dump, stop, continue, or ignore;
- **ignore** (`SIG_IGN`): the kernel discards the signal;
- **catch**: run a function of the program's own, a **handler**, installed with `sigaction(2)`.

Dispositions are per process, not per thread. Two rules decide what a new process starts with, and both come straight from signal(7) and execve(2):

- After `fork()`, the child inherits a copy of every disposition.
- After `execve()`, **caught** signals are reset to the default, because the handler functions belonged to the old program and no longer exist. **Ignored** signals stay ignored.

You can watch both rules at once. This bash ignores `SIGUSR1`, catches `SIGUSR2`, and then execs `sed`, which prints its own status lines:

```console verify=output
$ bash -c 'trap "" USR1; trap "echo hi" USR2; exec sed -n "/^Sig[IC]/p" /proc/self/status'
SigIgn:	0000000000000200
SigCgt:	0000000000000000
```

`SIGUSR1` (signal 10) is still ignored after the exec: bit 9 is `0x200`. The `SIGUSR2` handler is gone. That's exactly how `nohup` works: it ignores `SIGHUP` and then execs your command, which inherits the ignored hang-up.

## Blocked and pending

A process can also **block** signals. A blocked signal isn't lost and isn't ignored: the kernel marks it **pending** and delivers it as soon as the process unblocks it. Programs block signals around critical sections, for example while updating a data structure that a handler also touches. The set of blocked signals is the **signal mask**, changed with `sigprocmask(2)`. Children inherit the mask at fork, and it survives exec.

Here Python blocks `SIGUSR1`, sends `SIGUSR1` to itself, and then reads its own status:

```console verify=output
$ python3 -c 'import os, signal; signal.pthread_sigmask(signal.SIG_BLOCK, {signal.SIGUSR1}); os.kill(os.getpid(), signal.SIGUSR1); print(open("/proc/self/status").read(), end="")' | grep -E '^(SigPnd|ShdPnd|SigBlk|SigIgn|SigCgt)'
SigPnd:	0000000000000000
ShdPnd:	0000000000000200
SigBlk:	0000000000000200
SigIgn:	0000000001001000
SigCgt:	0000000000000002
```

`SIGUSR1` is both blocked (`SigBlk`) and pending. It appears in `ShdPnd`, the *shared* pending set, because `kill()` targets the process as a whole; `SigPnd` holds signals aimed at one particular thread. The other lines are Python's own choices: it catches `SIGINT` (to raise `KeyboardInterrupt`) and ignores `SIGPIPE` and `SIGXFSZ`.

> [!NOTE]
> **Standard signals don't queue.** The pending set is a set of bits, so if `SIGCHLD` arrives five times while it's blocked, one bit is set and the handler runs once. Real-time signals (`SIGRTMIN` to `SIGRTMAX`, which `kill -l` lists as 34 to 64 here) are different: each one is queued and delivered separately. Keep this in mind for the zombie exercise below.

## Reading the masks in /proc

proc_pid_status(5) documents six signal lines in `/proc/<pid>/status`:

| Field | Meaning |
|---|---|
| `SigQ` | Queued signals for this user / the limit (`RLIMIT_SIGPENDING`) |
| `SigPnd` | Pending for this thread |
| `ShdPnd` | Pending for the whole process |
| `SigBlk` | Blocked (the signal mask) |
| `SigIgn` | Ignored |
| `SigCgt` | Caught: a handler is installed |

Each mask is 64 bits written as 16 hexadecimal digits, and **bit *n*−1 stands for signal *n***: the lowest bit is signal 1. To decode by hand, take the digits from the right, four bits each. Python's `SigIgn` above, `0000000001001000`, has the hex digit 1 in the 4th position from the right (bits 12–15, so bit 12) and in the 7th (bits 24–27, so bit 24). Bits 12 and 24 are signals 13 and 25.

bash's arithmetic does the same with a loop, and `kill -l` turns numbers into names:

```console verify=output
$ mask=0000000001001000; for i in $(seq 64); do if (( 0x$mask >> (i - 1) & 1 )); then kill -l $i; fi; done
PIPE
XFSZ
```

`(( … ))` evaluates an arithmetic expression, `0x$mask` reads the mask as hexadecimal, `>> (i - 1)` shifts bit *i*−1 to the bottom, and `& 1` keeps just that bit. `ps` can show the four masks as columns too: `ps -o pid,blocked,ignored,caught,pending,comm -p PID`.

::exercise[decode-the-handlers]

## Two signals no one can catch

signal(7) is blunt: `SIGKILL` and `SIGSTOP` cannot be caught, blocked, or ignored. `sigaction()` refuses with `EINVAL`:

```console verify=output exit=1
$ python3 -c 'import signal, sys; sys.excepthook = lambda t, e, tb: print(e); signal.signal(signal.SIGKILL, print)'
[Errno 22] Invalid argument
```

(The `excepthook` just prints the error without a full traceback.) bash is less honest: `trap "echo nope" KILL` returns 0 without complaint, but the kernel never installed anything. Remember this when a script's "cleanup on kill" never runs.

## trap: handlers in the shell

In bash, `trap` sets dispositions:

| Command | Effect |
|---|---|
| `trap 'commands' TERM INT` | Catch: run *commands* when the signal arrives |
| `trap '' HUP` | Ignore |
| `trap - TERM` | Back to the default |
| `trap -p` | List the traps that are set |
| `trap 'commands' EXIT` | Not a signal: run *commands* whenever the shell exits |

The usual pattern puts cleanup in `EXIT` and turns signals into a normal exit, so the cleanup runs once whatever the cause:

```console verify=output
$ bash -c 'trap "echo cleaning up" EXIT; trap "exit 0" TERM; kill -TERM $$; echo not reached'
cleaning up
```

One subtlety from the bash manual: if bash is waiting for a foreground command to finish when a trapped signal arrives, the trap runs only **after** that command completes. A script sitting in `sleep 600` won't react to `SIGTERM` for up to ten minutes. Run the long command in the background and `wait` for it instead: a trapped signal makes the `wait` builtin return at once (with a status above 128), and the trap runs straight away.

## Zombies and SIGCHLD

When a child ends, the kernel keeps its PID and exit status in the process table and sends the parent **`SIGCHLD`**. The dead child is a **zombie** until the parent collects the status with one of the wait calls; wait(2) calls this "reaping". A parent can stay on top of it in three ways:

1. Call `wait()`/`waitpid()` in its main loop.
2. Install a `SIGCHLD` handler that reaps. Because standard signals don't queue, one `SIGCHLD` may stand for several dead children, so a correct handler **loops**: `while (waitpid(-1, NULL, WNOHANG) > 0) ;`. `WNOHANG` makes `waitpid()` return 0 instead of sleeping when no more children have ended.
3. Explicitly set `SIGCHLD` to `SIG_IGN` (or use the `SA_NOCLDWAIT` flag). Then children don't become zombies at all. Oddly, the *default* disposition of `SIGCHLD` is also "ignore", but only an explicit `SIG_IGN` has this effect (wait(2), NOTES).

A parent with a handler that calls `waitpid()` only once per signal works most of the time, until several children end close together. Then the leftovers stay zombies until something triggers the handler again.

::exercise[reap-without-killing]

## Orphans and who reaps them

If a parent exits before its children, the children are **orphans**. The kernel re-parents them to the nearest ancestor that has marked itself a **subreaper** (with `prctl(PR_SET_CHILD_SUBREAPER)`, which lets a service manager keep track of everything its services start), or, if there is none, to the init process of their PID namespace. When an orphan later ends, its new parent receives the `SIGCHLD` and reaps it. Here the parent `bash -c` prints its child's PID and exits immediately:

```console verify=output
$ pid=$(bash -c 'sleep 30 >/dev/null 2>&1 & echo $!'); ps -o ppid= -p $pid; kill $pid
      1
```

The orphaned `sleep` now has PPID 1: tini, this container's init, adopted it and will reap it. Your own shell is different again: it was started by `docker exec` from outside the container's PID namespace, so it shows a PPID of 0, but anything it leaves behind is still adopted by PID 1 inside the namespace.

## What you learned

- Every signal has a disposition: default, ignore or catch. `fork()` copies them; `execve()` resets caught signals to the default but keeps ignored ones.
- Blocked signals stay pending until unblocked; standard signals don't queue, real-time signals do.
- `/proc/<pid>/status` shows `SigPnd`, `ShdPnd`, `SigBlk`, `SigIgn` and `SigCgt` as hex masks in which bit *n*−1 is signal *n*.
- `SIGKILL` and `SIGSTOP` can't be caught, blocked or ignored; bash's `trap` runs only between commands.
- A zombie lasts until its parent waits. A `SIGCHLD` handler must loop over `waitpid(…, WNOHANG)`; orphans are adopted and reaped by a subreaper or by PID 1.
