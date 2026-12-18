# What is a process?

A program is a file on disk, such as `/usr/bin/sleep`. A **process** is that program while it runs: the kernel has loaded it into memory, given it a number, and keeps track of what it's doing. Run the same program three times and you get three processes. Everything you'll do with processes in this module, from watching them to stopping them, starts with knowing how to find them and how they're related.

## PIDs and PPIDs

The kernel gives every process a **process ID**, or **PID**: a positive whole number that's unique while the process runs. PIDs count upwards and are reused after they wrap around, so a PID only identifies a process while it's alive.

Every process is also started by another process, its **parent**. A process's record holds its parent's PID, the **PPID**. When you type `ls` in the terminal, your shell (bash) starts the `ls` process, so bash is its parent. The details of how a process creates another are covered in the Expert level; here, what matters is that *every process has exactly one parent*, so all processes form one family tree.

`ps` (*process status*) prints a snapshot of processes. `-p 1` picks the process with PID 1, and `-o` chooses the columns:

```console verify=output
$ ps -o pid,ppid,comm -p 1
    PID    PPID COMMAND
      1       0 tini
```

PID 1 is at the root of the tree. Its PPID is 0, which isn't a real process: it means "no parent here".

## PID 1: the init process

The first process the kernel starts gets PID 1 and is called **init**. On a normal Ubuntu machine it's systemd. In this course's container it's **tini**, a tiny init designed for containers. Its whole command line is in `/proc/1/cmdline`, with the arguments separated by null bytes, which `tr` turns into spaces:

```console verify=output
$ tr '\0' ' ' < /proc/1/cmdline; echo
/usr/bin/tini -- sleep infinity
```

So tini started one child, `sleep infinity`, whose only job is to keep the container alive. An init has three duties, and tini does all of them:

- **Start the system.** It's the ancestor of everything else. systemd starts services; tini starts the one command it was given.
- **Adopt orphans.** When a process's parent exits first, the kernel gives the orphaned process a new parent: the init process.
- **Reap zombies.** When a process exits, a small record with its exit status stays behind until its parent collects it. Init collects the records of every orphan it adopts. You'll see why that matters below.

> [!WARNING]
> If PID 1 ends, the kernel kills every other process in the container, and the container stops. That's why PID 1 belongs to root, why you can't signal it as an ordinary user, and why you should never try it with `sudo`.

## Where your shell fits

Your terminal's shell is a process too. Ask it for its parent's PID, which bash keeps in the variable `$PPID`:

```console verify=output
$ echo $PPID
0
```

Not 1, but 0. The app starts your shell with `docker exec`, which creates it from *outside* the container. Inside the container, processes live in their own PID numbering (a *PID namespace*), and a process whose parent is outside that namespace sees its PPID as 0. So in this course your shell is the root of its own little tree, next to tini's. On a regular Linux machine, a terminal shell's parent is the terminal program or the SSH server.

## Listing every process: ps aux and ps -ef

On its own, `ps` only shows your processes that are attached to the current terminal. Two classic spellings show **all** processes. They come from two Unix traditions, and both are worth reading fluently:

```bash
ps aux
ps -ef
```

`ps aux` uses BSD-style options, written without a dash: `a` lifts the "only your own processes" restriction, `x` lifts the "must have a terminal" restriction, so together they select every process, and `u` gives a user-oriented format. Its columns are:

| Column | Meaning |
|---|---|
| `USER` | The process's owner |
| `PID` | Process ID |
| `%CPU` | CPU time used divided by the time it has been running, as a percentage |
| `%MEM` | Share of physical memory it occupies (its RSS) |
| `VSZ` | Virtual memory size in KiB: everything mapped, used or not |
| `RSS` | Resident set size in KiB: the physical memory it actually occupies |
| `TTY` | Its controlling terminal, such as `pts/0`; `?` means none |
| `STAT` | Process state, explained below |
| `START` | When it started |
| `TIME` | Total CPU time used so far |
| `COMMAND` | The command line with its arguments |

`ps -ef` uses standard Unix options: `-e` selects every process and `-f` gives the full format, with `UID`, `PID`, `PPID`, `C` (CPU use as a whole percentage), `STIME` (start time), `TTY`, `TIME` and `CMD`. Its big advantage is the `PPID` column, so `ps -ef` is the one to reach for when you're asking "who started this?".

> [!TIP]
> `ps -o` builds your own table. `ps -eo pid,ppid,stat,comm` shows every process with just those four columns. `comm` is the short program name; `args` is the full command line.

## Process states

The `STAT` column starts with a letter for the state the process is in:

| Letter | State |
|---|---|
| `R` | Running, or ready to run and waiting for a CPU |
| `S` | Sleeping, waiting for something: input, a timer, a child |
| `D` | Uninterruptible sleep, usually waiting for I/O such as a disk. Signals have to wait until it wakes up. |
| `T` | Stopped, for example by Control-Z (more in the Job control lesson) |
| `t` | Stopped by a debugger |
| `Z` | Zombie: finished, but its parent hasn't collected its exit status yet |
| `I` | Idle kernel thread |

Most processes, most of the time, are in `S`: they're waiting. Extra characters may follow:

- `s`: the process is a session leader, such as a login shell;
- `+`: it's in the foreground of its terminal;
- `l`: it's multi-threaded;
- `<` and `N`: high and low priority (the last lesson of this module covers priorities).

So `Ss` reads as "sleeping session leader" and `R+` as "running in the foreground".

## Seeing the tree

The `--forest` option draws the parent–child relationships as ASCII art in the command column:

```bash
ps -ef --forest
```

`pstree` draws the whole tree more compactly, starting from PID 1. `-p` adds each PID in brackets:

```bash
pstree -p
```

Without `-p`, identical branches are merged: three `sleep` children of one parent appear as `3*[sleep]`. You'll see this lesson's processes hanging below `tini`. They were started by a setup script that has since exited, so tini adopted them. Your own shell doesn't appear, because its parent is outside the container; `pstree -p $$` draws the tree below your shell instead (`$$` is your shell's own PID).

::exercise[find-the-parent]

## Zombies

When a process exits, the kernel frees its memory straight away but keeps a small entry in the process table: its PID and its exit status. The parent is expected to collect that status, which is called **reaping**. Until it does, the finished process is a **zombie**: state `Z`, shown in `ps` as `[name] <defunct>`, with no memory and no command line.

A zombie can't be killed, because it's already dead. Signals bounce off it. A handful of zombies are harmless, but a buggy parent that never reaps can pile them up until the system runs out of PIDs. The fix is to deal with the parent: when the parent exits, its children (zombies included) are adopted by PID 1, and init reaps them immediately. That's the second reason every system needs an init.

To end a process you own, give its PID to `kill`:

```bash
kill 1234
```

That politely asks process 1234 to terminate; the Signals lesson explains exactly what it sends. You can only do this to your own processes.

::exercise[clear-the-zombie]

## What you learned

- A process is a running program. The kernel gives each one a PID, and records its parent's PID as its PPID.
- PID 1 is the init process (tini here): it starts the system, adopts orphans and reaps zombies.
- `ps aux` and `ps -ef` list every process; `--forest` and `pstree` show the family tree.
- The `STAT` letters `R`, `S`, `D`, `T` and `Z` tell you what a process is doing, or not doing.
- A zombie is a finished process waiting for its parent; ending the parent lets init reap it.
