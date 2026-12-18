# Watching processes

`ps` takes a photo. When a machine feels slow, you want a film: which processes are busy right now, how much memory they hold, and what they're working on. This lesson covers the live monitors `top` and `htop`, the `/proc` files they read from, and `lsof`, which answers the classic question "who has this file open?".

## top: the live view

Start it and let it run for a few seconds:

```bash
top
```

`top` redraws every three seconds. The upper part is the **summary area**:

- **Line 1**, like `uptime`: the time, how long the system has been up, the number of logged-in users and the **load average** over the last 1, 5 and 15 minutes. The load is the average number of processes that were running or waiting for a CPU (state `R`) or waiting for disk I/O (state `D`). As a rule of thumb, a load equal to the number of CPUs means they are all busy; much higher means processes are queuing.
- **Tasks**: the total, and how many are running, sleeping, stopped and zombie.
- **%Cpu(s)**: how CPU time was spent since the last refresh. `us` is user processes, `sy` the kernel, `ni` niced user processes, `id` idle, `wa` waiting for I/O, `hi` and `si` hardware and software interrupts, and `st` time stolen by the hypervisor from this virtual machine.
- **MiB Mem** and **MiB Swap**: total, free and used memory, `buff/cache` (memory the kernel uses for caching files, which it can give back), and `avail Mem`, the estimate of how much a new program could use without swapping.

> [!NOTE]
> A container shares the kernel with its host, so these numbers describe Docker's whole Linux virtual machine on your Mac, not just this container. The memory total, for example, is the VM's memory, not the container's limit.

Below is the **task area**, one line per process:

| Column | Meaning |
|---|---|
| `PID`, `USER` | Process ID and owner |
| `PR`, `NI` | Scheduling priority and nice value. For normal processes `PR` is 20 plus `NI`. |
| `VIRT` | Virtual memory in KiB: everything mapped, used or not |
| `RES` | Resident memory in KiB: what's actually in RAM |
| `SHR` | The part of `RES` that can be shared with other processes, such as libraries |
| `S` | State: `R`, `S`, `D`, `T`, `Z`, as in `ps` |
| `%CPU` | Share of CPU time since the last refresh. 100% means one whole CPU, so a multi-threaded program can show more. |
| `%MEM` | `RES` as a share of physical memory |
| `TIME+` | Total CPU time used, to hundredths of a second |
| `COMMAND` | The program name |

`top` is driven by single keys while it runs:

| Key | Action |
|---|---|
| `P` / `M` / `T` | Sort by CPU, memory or total CPU time |
| `c` | Toggle between program names and full command lines |
| `u` | Show only one user's processes |
| `1` | Show each CPU separately |
| `k` | Send a signal to a process (it asks for a PID; the default signal is `SIGTERM`) |
| `r` | Renice a process |
| `h` | Help |
| `q` | Quit |

For a one-off, non-interactive snapshot, for example in a script, use batch mode: `top -b -n 1` prints one refresh and exits.

## htop: the friendlier top

`htop` shows the same information with coloured meters, scrolling and the mouse:

```bash
htop
```

Its function keys are listed along the bottom: **F3** or `/` searches, **F4** or `\` filters, **F5** or `t` shows the tree, **F6** chooses the sort column, **F9** or `k` sends a signal to the selected process, and **F10** or `q` quits. **F7** and **F8** change the nice value; as the manual says, raising priority can only be done by the superuser (the last lesson of this module explains why).

## Inside /proc

Neither `ps`, `top` nor `htop` has a secret line to the kernel. They read **`/proc`**, a filesystem the kernel generates on the fly, with one directory per process named after its PID. You can read it too:

```console verify=output
$ cat /proc/1/comm
tini
$ grep -E '^(Name|State|PPid)' /proc/1/status
Name:	tini
State:	S (sleeping)
PPid:	0
```

The most useful entries in `/proc/<pid>/`:

| Entry | What it holds |
|---|---|
| `status` | A readable summary: `Name`, `State`, `PPid`, `Uid`, memory such as `VmRSS`, `Threads`, and the signal masks |
| `cmdline` | The full command line, arguments separated by null bytes |
| `comm` | The short program name |
| `cwd` | A symbolic link to the process's current working directory |
| `exe` | A symbolic link to the program file that's running |
| `fd/` | One symbolic link per open file descriptor: `0` is standard input, `1` standard output, `2` standard error, then every other open file, pipe and socket |
| `environ` | The environment variables it started with |
| `limits` | Its resource limits |

`/proc/self` always points to the directory of whichever process is reading it, and `$$` is your shell's own PID:

```console verify=output
$ readlink /proc/self/exe
/usr/bin/readlink
$ cd /etc
$ readlink /proc/$$/cwd
/etc
```

To see a process's open files, list its `fd` directory with `ls -l /proc/<pid>/fd`. `pwdx <pid>` prints a process's working directory in one step.

### Who may look

`status`, `cmdline` and `limits` are readable by everyone. `cwd`, `exe`, `fd` and `environ` are private: reading them needs the same permission as attaching a debugger to the process, which means you must own the process, or have the `CAP_SYS_PTRACE` capability. In this container, even root lacks that capability, so root can't look inside *your* processes:

```console verify=output exit=1
$ cd /proc/$$
$ sudo readlink -v cwd
readlink: cwd: Permission denied
```

On a normal Linux machine `sudo` would succeed. Here, inspect your own processes as yourself, without `sudo`.

::exercise[follow-the-wanderer]

## lsof: who has this file open?

`lsof` (*list open files*) walks through `/proc/*/fd` and friends and prints one line per open file:

```bash
lsof ~/lessons/monitoring/report.csv
lsof -p 1234
lsof -u learner
lsof +D ~/lessons
```

The first asks which processes have one file open, `-p` lists everything one process has open, `-u` selects a user's processes, and `+D` searches a whole directory tree. `-t` prints only the PIDs, which is handy for scripts.

The `FD` column says how each file is used: a number for a file descriptor, followed by its mode (`r` read, `w` write, `u` both), so `3w` is descriptor 3 open for writing. Special names include `cwd` (working directory), `rtd` (root directory), `txt` (the program itself) and `mem` (a memory-mapped file such as a shared library).

This is how you answer "why can't I unmount this disk?" or "which program keeps writing to this log?".

> [!WARNING]
> `lsof` can only report what it's allowed to read in `/proc`. Here `sudo lsof` sees *less* than you do, because root can't read your processes' `fd` directories. If `lsof` prints nothing for a file you know is open, check who you're running it as.

To stop a process once you know its PID, `kill <pid>` asks it to end, as in the previous lesson.

::exercise[free-the-file]

## What you learned

- `top` and `htop` show live CPU, memory and load; sort with `P` and `M` in `top`, and quit with `q`.
- The load average counts processes that are running, waiting for a CPU or waiting for disk I/O.
- Every tool reads `/proc/<pid>/`: `status`, `cmdline`, `cwd`, `exe`, `fd` and more.
- `cwd`, `fd` and `environ` are only readable by the process's owner (or with `CAP_SYS_PTRACE`).
- `lsof` finds which processes have a file open.
