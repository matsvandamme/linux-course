# Kernel and user space

Every program you've run in this course, from `ls` to `nginx`, has one thing in common: none of them can touch the hardware. They can't read a disk block, send a network packet or even allocate a page of memory by themselves. They all ask the **kernel**, and the kernel decides. In this lesson you'll look at that boundary, the **system call**, watch real programs cross it with `strace`, and see why every container on your Mac shares one kernel.

## Two modes of running code

A modern CPU can run code in at least two privilege levels. The kernel runs in the privileged one, and everything else runs in the unprivileged one:

| | Kernel mode | User mode |
|---|---|---|
| Runs | the kernel and its drivers | every program: shells, daemons, databases, even `root`'s |
| x86-64 name | ring 0 | ring 3 |
| aarch64 name | exception level EL1 | exception level EL0 |
| Can do | anything: talk to devices, change page tables, stop other processes | compute in its own memory, and nothing else |

x86 defines four rings (0 to 3) and aarch64 four exception levels (EL0 to EL3), but Linux uses only two of them for ordinary work: ring 0 and ring 3 on x86, EL1 and EL0 on Arm. (On Arm, EL2 is where a hypervisor lives, and the kernel's boot documentation says the kernel is entered at EL2 or EL1.) The CPU enforces the split in hardware, together with the memory management unit: a program in user mode sees only its own virtual address space, and an instruction that touches a device or another process's memory raises an exception instead of running.

> [!NOTE]
> **root** is not the same thing as kernel mode. `root` is a *user* of the system: a number, UID 0, that the kernel is willing to say "yes" to more often. A root process still runs in user mode and still needs the kernel for everything.

Everything the kernel does for programs is exposed through one narrow door.

## System calls: the only door

A **system call** (syscall) is a request from a user-mode program to the kernel: "open this file", "give me 4 KiB of memory", "start this program", "write these bytes to file descriptor 1". The program loads a syscall number and arguments into registers and executes a special instruction (`syscall` on x86-64, `svc` on aarch64). The CPU switches to kernel mode, jumps to a fixed entry point of the kernel, the kernel does the work, and execution returns to the program with a result, or with a negative error number that the C library turns into `errno`.

Programs rarely do this by hand. They call **wrapper functions** in the C library: `open()`, `read()`, `write()` and friends. As `syscalls(2)` puts it, "The system call is the fundamental interface between an application and the Linux kernel", and the wrapper is usually thin, "doing little work other than copying arguments to the right registers". Linux has several hundred system calls, and `man 2 syscalls` lists them all.

### Watching syscalls with strace

`strace` runs a command and prints every system call it makes, with its arguments and its result. It's the best way to *see* the boundary. Trace just the `write` calls of `echo`:

```console verify=output
$ cd $(mktemp -d)
$ strace -e trace=write -o trace.txt echo hi
hi
$ cat trace.txt
write(1, "hi\n", 3)                     = 3
+++ exited with 0 +++
```

- `-e trace=write` limits the output to the named syscall (a comma-separated list works too, and so do groups such as `trace=file` or `trace=process`).
- `-o trace.txt` writes strace's output to a file. Without it strace prints to **stderr**, which mixes with the program's own output.

The line says: the program called `write` on file descriptor 1 (standard output), with the bytes `hi` and a newline, `3` bytes in all, and the kernel answered `3`, meaning all three were written. That's what `echo` is, underneath: one `write`.

Every program starts the same way: the shell asks for a new process and calls `execve`, the syscall that replaces a process's program with a new one. The first line of any trace shows it:

```console verify=output
$ strace -e trace=execve -o trace.txt true
$ head -1 trace.txt | cut -d, -f1
execve("/usr/bin/true"
```

The rest of that line holds the argument list and the number of environment variables, which vary, so `cut -d, -f1` keeps just the first comma-separated field.

Failures are visible too. A syscall that fails returns `-1` plus the name of the error:

```console verify=output
$ strace -e trace=openat -o trace.txt cat /nonexistent 2>/dev/null; grep nonexistent trace.txt
openat(AT_FDCWD, "/nonexistent", O_RDONLY) = -1 ENOENT (No such file or directory)
```

`openat` is how modern Linux opens a file (`AT_FDCWD` means "relative to the current directory"), and `ENOENT` is "no such file or directory". The message you see from `cat` is the C library turning that error into text. When a program fails with a vague message, `strace` tells you *which* file, socket or permission it was really stopped by. Which is exactly what you'll do in a moment.

> [!TIP]
> Useful strace options: `-f` follows child processes, `-c` prints a summary table of syscall counts and times (the numbers differ on every run, so run it yourself), and `-p PID` attaches to a running process of yours. Tracing works here because a process is always allowed to trace its own children.

### The syscalls behind uname

The `uname` command is another good example, because the kernel itself fills in the answer. Its man page describes the call: `uname()` "returns system information in the structure pointed to by buf", a struct with the fields `sysname`, `nodename`, `release`, `version` and `machine`.

```console verify=output
$ strace -e trace=uname -o trace.txt uname -r > /dev/null
$ grep -o '^uname' trace.txt
uname
```

All of `uname`'s options are just different pieces of that one structure:

| Option | Field | Meaning |
|---|---|---|
| `-s` | `sysname` | kernel name, always `Linux` here |
| `-n` | `nodename` | the host name |
| `-r` | `release` | the kernel release, such as `7.0.14-linuxkit` |
| `-v` | `version` | build string: build number, `SMP`, `PREEMPT`, and the build date |
| `-m` | `machine` | the CPU architecture (`aarch64` or `x86_64`) |

`uname -a` prints them all. The same build information, plus the compiler, is in the file `/proc/version`:

```bash
cat /proc/version
```

It looks like `Linux version 7.0.14-linuxkit (root@buildkitsandbox) (gcc (Alpine 15.2.0) 15.2.0, GNU ld …) #1 SMP PREEMPT …`: the release, then the user and host that built the kernel, then the compiler and linker, then the same build string `uname -v` gave you. `/proc/version` is not a file on any disk; reading it makes the kernel format its own version data on the spot. The kernel's name and release are never stored in user space, which is why this container can run Ubuntu 24.04 files on a kernel that isn't Ubuntu's.

::exercise[kernel-fields]

## The fast path: the vDSO

A system call isn't free: switching modes, saving registers and switching back costs far more than a normal function call. Some questions are asked so often, and have such harmless answers, that the kernel avoids the switch altogether. The classic one is "what time is it?".

The kernel maps a tiny shared library, the **vDSO** (*virtual dynamic shared object*), into every process. It contains functions such as `clock_gettime` that read a clock from memory the kernel keeps up to date, so the C library can answer **without entering the kernel**. `vdso(7)` explains: the information "is also not secret—any application in any privilege mode … will get the same answer", so "a call … changes from a system call to a normal function call and a few memory accesses". Prove it with `date`, which must read the clock:

```console verify=output
$ strace -e trace=clock_gettime,gettimeofday -o trace.txt date > /dev/null
$ cat trace.txt
+++ exited with 0 +++
$ grep -c '\[vdso\]' /proc/self/maps
1
```

`date` asked for the time and the trace contains no time syscall at all: the call was served in user space by the vDSO. And every process's memory map has a `[vdso]` region, which is the kernel's gift to it. (The map also has a `[vvar]` region, where the kernel stores the data the vDSO reads.) `/proc/self/maps` lists the memory regions of the process reading it, here `grep`.

> [!NOTE]
> On x86-64 you may see the word *vsyscall* in this context. That's an older, fixed-address ancestor of the vDSO. The kernel command line of the Docker Desktop VM this lesson was written on contained `vsyscall=emulate` (you'll read your own in *How Linux boots*): a setting that matters for old x86-64 binaries and means nothing on aarch64.

## Containers don't have a kernel

Now the question that puzzles everybody: this container runs Ubuntu 24.04, whose own kernel is 6.8, yet `uname -r` says `7.0.x-linuxkit`. The answer follows from what you just learned. A program has no kernel of its own; it makes syscalls into **the** kernel that's running. A container is just a set of ordinary processes, started with a private view of files, process IDs, network and host name (you'll build those views in the namespaces module), but they all call the same kernel as every other process on the machine.

On a Mac, Docker Desktop runs one small Linux virtual machine and every container is a group of processes inside it. So:

- every container reports the **same** `uname -r` as the VM, whatever distribution is inside it;
- the Ubuntu files give you Ubuntu's *user space* (`bash`, `apt`, glibc), nothing more;
- loading a driver or changing a global kernel setting from one container affects all of them, which is why containers aren't allowed to (you'll see how in the next lessons).

You can check this from your own Mac terminal, outside the course. Two containers from different distributions print the same kernel, which also differs from the Mac's own (macOS has no Linux kernel at all):

```bash
docker run --rm alpine uname -r
docker run --rm ubuntu:24.04 uname -r
uname -r
```

Inside this container the same fact shows up as time. `/proc/uptime` is the **kernel's** uptime, which started when the VM booted, while process 1 of this container started when the container did:

```console verify=output
$ [ "$(cut -d. -f1 /proc/uptime)" -gt "$(ps -o etimes= -p 1)" ] && echo "the kernel is older than this container"
the kernel is older than this container
```

`ps -o etimes= -p 1` prints the elapsed seconds since process 1 started (the `=` drops the heading). A real machine boots its own kernel and then starts process 1, so the two numbers would be almost equal.

What a container *does* get of its own is a **view**: its own host name, for example. `uname -n` reads the `nodename` the container's UTS namespace holds, so it matches `hostname` but not the VM's:

```console verify=output
$ [ "$(uname -n)" = "$(hostname)" ] && echo same
same
```

Next, one more strace exercise, this time as a detective. Real tools fail with messages like "cannot open configuration". `strace` tells you what they looked for.

::exercise[missing-config]

## What you learned

- The CPU has a privileged mode (ring 0, EL1) for the kernel and an unprivileged one (ring 3, EL0) for every program, `root` included. System calls are the only way across.
- `strace -e trace=… -o file command` shows the syscalls a program makes, their arguments and results, such as `openat(...) = -1 ENOENT`; `execve` starts every program.
- `uname` reports fields the kernel fills in (`-s -n -r -v -m`), and `/proc/version` adds the builder and compiler.
- The vDSO answers hot, harmless questions such as the time without entering the kernel, so `date` shows no time syscall.
- A container has no kernel of its own: all containers and the Docker VM share one, and only user-space files and per-container views differ.
