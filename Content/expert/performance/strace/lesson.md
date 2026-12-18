# Tracing system calls

A program can't touch the outside world on its own. To open a file, read the network, start another program or allocate memory, it asks the kernel through a **system call**. That makes system calls the perfect place to watch: they are the program's entire conversation with the system, and you can listen in without the source code and without recompiling.

`strace` does exactly that. It runs a program (or attaches to a running one), and prints every system call with its arguments and its result. When a program fails with a useless message, or is slow for no visible reason, `strace` is often the fastest way to find out why.

## A first trace

Put `strace` in front of any command:

```bash
strace cat /nonexistent
```

You get a lot of lines. Every one is a system call, in the form `name(arguments) = result`:

```text
openat(AT_FDCWD, "/nonexistent", O_RDONLY) = -1 ENOENT (No such file or directory)
```

This line is `cat` asking the kernel to open `/nonexistent` for reading, and the kernel answering that it failed with the error **ENOENT**. A successful call returns its normal result (for `openat`, the new file descriptor number, such as `3`). A failed call returns `-1`, the error's symbolic name and its message. The error names are the key to reading a trace:

| Error | Means | Typical cause |
|---|---|---|
| `ENOENT` | No such file or directory | Wrong path, or a file that was never created |
| `EACCES` | Permission denied | File permissions, or a directory you can't enter |
| `EEXIST` | File exists | Creating something that's already there |
| `ECONNREFUSED` | Connection refused | Nothing is listening on that port |
| `EAGAIN` | Resource temporarily unavailable | A non-blocking call that has nothing yet; usually not a bug |

The program's own output and `strace`'s output are different streams: `strace` writes to standard error. You'll often want to capture a trace in a file with `-o`, or filter it with `2>&1 | grep`.

```console verify=output
$ strace -e trace=openat cat /nonexistent 2>&1 | grep '"/nonexistent"'
openat(AT_FDCWD, "/nonexistent", O_RDONLY) = -1 ENOENT (No such file or directory)
```

> [!NOTE]
> Don't expect a short trace. Every dynamically linked program starts with the dynamic loader opening libraries and configuration, and many of those probes legitimately fail: `/etc/ld.so.preload` and locale files are classic examples. Part of the skill is knowing which failures are normal noise. The interesting ones are the failures right before the program gives up.

## Choosing what to see

Most traces are too noisy to read in full. Filter with `-e`:

| Option | What it shows |
|---|---|
| `-e trace=openat,read` | Only the named system calls |
| `-e trace=%file` | Every call that takes a file name (`open`, `stat`, `execve`...) |
| `-e trace=%network` | Network calls (`socket`, `connect`, `bind`, `sendto`...) |
| `-e trace=%process` | Process lifecycle calls (`clone`, `execve`, `wait4`, `exit_group`) |
| `-e trace=%memory` | Memory calls (`mmap`, `brk`...) |
| `-e status=failed` | Only calls that returned an error |

The `%` names are groups; older spellings such as `-e trace=file` still work, but the `%` form is the current one. Filters combine: `-e trace=%file -e status=failed` is "every file operation that failed", usually the first thing to ask.

A few options make each line more readable:

| Option | Effect |
|---|---|
| `-y` | Show the path next to each file descriptor: `read(3</etc/hostname>, ...)` |
| `-yy` | The same, and decode sockets (`TCP:[127.0.0.1:44312->127.0.0.1:8080]`) |
| `-s 200` | Print strings up to 200 bytes instead of the default 32 (file names are always printed in full) |
| `-T` | Append the time spent *inside* each call: `<0.000123>` |
| `-tt`, `-r` | Prefix every line with a wall-clock timestamp, or the time since the previous call |
| `-o FILE` | Write the trace to `FILE` instead of standard error |
| `-q`, `-qq` | Suppress attach/detach messages, and exit status messages too |

Descriptors are numbers; `-y` turns them back into names, which is how you answer "which file was this program reading?":

```console verify=output
$ strace -yy -e trace=read cat /etc/hostname 2>&1 | grep -o '</etc/hostname>' | sort -u
</etc/hostname>
```

## Following children and attaching

By default `strace` follows only the process it started. Most real programs start others: a shell runs commands, a web server forks workers. **`-f`** makes `strace` follow every child, and prefixes each line with its PID. Counting `execve` calls (every program started) shows the difference:

```console verify=output
$ strace -qq -e trace=execve -o ~/trace-one.txt sh -c 'ls /etc/hostname | cat' >/dev/null; grep -c 'execve(' ~/trace-one.txt
1
$ strace -f -qq -e trace=execve -o ~/trace-all.txt sh -c 'ls /etc/hostname | cat' >/dev/null; grep -c 'execve(' ~/trace-all.txt
3
```

Without `-f` you see only the shell starting; with it you also see `ls` and `cat`. (`-ff -o out` writes one file per process, `out.PID`, which is easier to read for big programs.)

To watch a program that's already running, **attach** with `-p PID`. The tracing stops, and the program carries on untraced, when you press Ctrl-C or the program ends. Attaching uses the same kernel facility as a debugger (`ptrace`), so it is subject to the same rules: you may trace your own processes, and in this container *nobody else's*, not even as root, because the container has no `CAP_SYS_PTRACE`:

```console verify=output
$ p=$(setsid sleep 300 >/dev/null 2>&1 & echo $!)
$ sudo strace -p $p 2>&1 | grep -o 'Operation not permitted'
Operation not permitted
$ timeout 2 strace -p $p -e trace=none 2>&1 | grep -c attached
1
$ kill $p
```

The `sudo` attempt fails with `EPERM` because root here has no more rights over the learner's processes than any other user would; the plain attach, as the owner, works. (On a normal Linux machine `sudo strace -p` would succeed.) So in this lab, always run `strace` as yourself on your own processes.

## Why strace slows things down

`strace` works by stopping the traced program twice around every system call: once on entry and once on exit, so the tracer can read the arguments and the result. For a program that makes millions of calls, that's a huge slowdown, and timings measured under `strace` can be far from reality. Treat it as a tool for finding *which* calls happen and *which* fail, not for measuring how fast the program normally runs. For `-f` traces, the `--seccomp-bpf` option asks the kernel to stop the program only for the calls you selected, which cuts the cost a lot when you filter. Never leave `strace` attached to a busy production process longer than you must.

## Diagnosing a program that fails mysteriously

Here is a working method that fits almost every "it just fails" problem:

1. **Run it and read its message.** Note exactly what it says, and its exit status (`echo $?`).
2. **Trace with a filter.** `strace -f -e trace=%file -e status=failed prog` for "can't find something", `-e trace=%network` for "can't connect".
3. **Find the fatal failure.** Skip the loader noise. Look at the last failed call before the program writes its error message (a `write(2, "...` line near the end).
4. **Fix the environment, not the program.** Create the file, fix the permission, start the service.
5. **Run it again.** If it fails differently, repeat: one trace often reveals several problems in sequence.

Try it on `pf-report`, a program in `~/lessons/strace/bin/` that refuses to start. It prints an unhelpful message and gives up. Make it work.

::exercise[missing-config]

Network failures read the same way: look for the `connect` call. Its trace line contains the address and port, and the error tells you why it failed:

```text
connect(3, {sa_family=AF_INET, sin_port=htons(8080), sin_addr=inet_addr("127.0.0.1")}, 16) = -1 ECONNREFUSED (Connection refused)
```

`ECONNREFUSED` means the machine answered but nothing is listening on that port: the fix is to start the service, not to change the program. (A timeout, or `ENETUNREACH`, would be a different problem.) `ss -ltn` lists listening TCP ports, and a throwaway listener such as `nc -lk 127.0.0.1 PORT` (`-l` listen, `-k` keep listening after each connection) or `python3 -m http.server PORT --bind 127.0.0.1` is enough for a program that only wants to connect.

`pf-fetch`, next to `pf-report`, can't reach "its service". Find out where it is trying to connect, and provide the service, keeping it running in the background.

::exercise[closed-port]

## Counting system calls

When the question isn't *what failed* but *what is it spending its time on*, ask for a summary with **`-c`**. `strace` stays quiet while the program runs, and when it ends it prints a table, one row per system call, sorted by time:

```bash
strace -c ls /etc > /dev/null
strace -c -S calls -o ~/lessons/strace/summary.txt some-program
```

The columns:

```console verify=output
$ strace -c -o ~/c.txt ls /etc >/dev/null; awk 'NR == 1 { $1 = $1; print }' ~/c.txt
% time seconds usecs/call calls errors syscall
```

| Column | Meaning |
|---|---|
| `% time`, `seconds` | The share, and the total, of time spent *inside the kernel* for this call |
| `usecs/call` | Average time per call, in microseconds |
| `calls` | How many times it was called |
| `errors` | How many of them failed |
| `syscall` | The name |

`-S calls` sorts by the number of calls (other keys: `time`, `errors`, `name`), and `-C` prints the summary *and* the normal trace. Two readings are most useful. A call with a **huge count** (hundreds of thousands of one-byte `read`s, or `stat` on the same file over and over) usually means the program works in tiny steps, and a larger buffer or some caching would help. A call with a **large share of the time** (`futex`, `poll`, `select`) often just shows the program waiting, which isn't CPU use at all. Remember the overhead: counts are exact, but the times are inflated by tracing.

`pf-crunch` makes one kind of system call far more than any other. Trace it with `-c` and save the table.

::exercise[count-syscalls]

## What you learned

- A system call line is `name(arguments) = result`; failures show the error name (`ENOENT`, `EACCES`, `ECONNREFUSED`) and are the clue to follow.
- Filter with `-e trace=%file`, `%network`, `%process` and `-e status=failed`; use `-y`/`-yy` to see file and socket names, `-T`/`-tt` for timing and `-o` to save the trace.
- `-f` follows children and `-p PID` attaches to a running process. In this lab you can only attach to your own processes; `sudo` doesn't help without `CAP_SYS_PTRACE`.
- To diagnose a failing program: read its message, trace the failed file or network calls, find the fatal one among the harmless noise, and fix the environment.
- `strace -c` summarises calls, errors and time per system call; `-S calls` sorts by count. Tracing slows the program down, so trust counts more than timings.
