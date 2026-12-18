# A first look at /proc and /sys

Every tool in this module, `uptime`, `free`, `nproc` and `lscpu`, had to get its numbers from the kernel somehow. Most of them do it by reading ordinary-looking files in two special directories, `/proc` and `/sys`. In this lesson you'll read those files yourself and find out why they aren't really files at all.

## Files that aren't on disk

Look at the size of `/proc/meminfo`, the file `free` reads. `stat` prints facts about a file, and `-c '%s %n'` asks for just its size in bytes and its name:

```console verify=output
$ stat -c '%s %n' /proc/meminfo
0 /proc/meminfo
```

Zero bytes. Yet it's full of text:

```bash
cat /proc/meminfo
```

That's because nothing in `/proc` is stored on a disk. `/proc` is a **pseudo-filesystem**: whenever a program opens one of its files and reads it, the kernel writes the answer on the spot, from its own live data. The size is 0 because the content doesn't exist until you ask. Read the same file twice and you get fresh numbers each time:

```bash
cat /proc/uptime
cat /proc/uptime
```

`findmnt` shows what kind of filesystem is mounted at a directory. `-n` leaves out the heading and `-o FSTYPE` asks for just the type:

```console verify=output
$ findmnt -n -o FSTYPE /proc
proc
```

The type is `proc`, a filesystem that lives entirely inside the kernel. Treat `/proc` and `/sys` as **live views of the kernel**, not as storage: you read them to ask the kernel a question, and in a few places you write to them to change a kernel setting.

## The system-wide files in /proc

A handful of files in `/proc` describe the whole machine:

| File | What it holds | Used by |
|---|---|---|
| `/proc/meminfo` | Memory statistics, one per line, such as `MemTotal`, `MemFree` and `MemAvailable`, in kB | `free` |
| `/proc/cpuinfo` | One block of lines per logical CPU, each starting with `processor : N` | `lscpu` |
| `/proc/uptime` | Two numbers: seconds since boot, and the total seconds the CPUs have spent idle | `uptime` |
| `/proc/loadavg` | The three load averages and the process counts | `uptime`, `w` |
| `/proc/version` | The kernel's version and build information | |

Try them:

```bash
head -n 3 /proc/meminfo
grep -c ^processor /proc/cpuinfo
cat /proc/uptime
```

- `head -n 3` shows the first three lines of `meminfo`: `MemTotal`, `MemFree` and `MemAvailable`. These are the `total`, `free` and `available` columns of `free`, in kB instead of MiB.
- `grep -c` counts matching lines instead of printing them, so it counts the `processor` lines: one per CPU, the same number `nproc` gave you.
- The second number in `/proc/uptime` is often larger than the first, because it adds up the idle time of **every** CPU.

What's in `cpuinfo` depends on the processor. On an Intel or AMD machine each block has a `model name` line. On Apple silicon there's a `Features` list and a few numeric IDs instead.

::exercise[mem-total]

## A folder for every process

List `/proc` and you'll see many directories whose names are numbers:

```bash
ls /proc
```

Each number is a **process ID** (PID), and each of those directories describes one running process. When a process ends, its directory vanishes. That's where `ps` and `top` get their information.

Your shell's own PID is in the special variable `$$`:

```bash
echo $$
ls /proc/$$
```

Some of the entries inside a process's folder:

| Entry | Meaning |
|---|---|
| `comm` | The command name, such as `bash` |
| `cmdline` | The full command line. The arguments are separated by invisible zero bytes, so `cat` runs them together. |
| `status` | A readable summary: name, state, PID, parent PID, owner and memory use |
| `cwd` | A link to the process's **current working directory** |
| `exe` | A link to the program file being run |
| `environ` | The process's environment variables |

There's also `/proc/self`, which always means "the process that's reading this right now". Each command below is a new process looking at itself:

```console verify=output
$ cat /proc/self/comm
cat
$ readlink /proc/self/cwd
/home/learner
$ cd /etc
$ readlink /proc/self/cwd
/etc
```

`cat /proc/self/comm` prints `cat`, because `cat` is the process reading it. `readlink` shows where a link points, and the `cwd` link follows you when you `cd`, because each new command starts in the shell's current directory. You can read the same link for any process you own: `ls -l /proc/PID/cwd` shows it as `cwd -> /some/path`.

Process 1 is special: it's the first process the system starts, and the parent of last resort for every other process. On a normal Ubuntu system it's `systemd`. In this container it's something much smaller:

```console verify=output
$ cat /proc/1/comm
tini
```

`tini` is a tiny program that many containers use as process 1. It starts the container's main program and cleans up after processes that end. That's another sign that a container isn't a whole booted system.

> [!NOTE]
> You can read many details of your own processes, but not all of other users' processes: files such as `environ` and the `cwd` link are private to the process's owner.

::exercise[mystery-process]

## Kernel settings in /proc/sys

`/proc/sys` holds the kernel's tunable settings, one per file. Some just show values you already know:

```console verify=output
$ cat /proc/sys/kernel/ostype
Linux
$ cat /proc/sys/kernel/hostname
linuxcourse
```

On a normal system, root can change a setting by writing a new value into its file, and the kernel applies it at once. In this container `/proc/sys` is mounted read-only, so the shared kernel is safe from experiments. The `sysctl` command and the Expert level cover these settings properly.

## /sys: the kernel's view of devices

`/sys` is a second pseudo-filesystem, called **sysfs**, and it's younger and tidier than `/proc`. Where `/proc` grew into a mix of process information and everything else, `/sys` mirrors the kernel's own model of devices, drivers and buses, and each file holds **one value**.

```console verify=output
$ findmnt -n -o FSTYPE,OPTIONS /sys
sysfs  ro,nosuid,nodev,noexec,relatime
```

It's of type `sysfs`, and the `ro` among its options means it's mounted read-only here.

The top-level directories group things in different ways:

| Directory | Contents |
|---|---|
| `/sys/devices` | Every device the kernel knows about, as one big tree |
| `/sys/class` | Devices grouped by what they do: `net` for network interfaces, `block` for storage and so on |
| `/sys/block` | One entry per block device, which is where `lsblk` finds disks |
| `/sys/bus` | Devices grouped by how they're connected, such as `pci` or `usb` |
| `/sys/module` | Kernel modules and their parameters |
| `/sys/kernel` | Settings and state of the kernel itself |

For example, `lo` is the *loopback* network interface, the one a machine uses to talk to itself. Its settings are files in `/sys/class/net/lo`:

```console verify=output
$ cat /sys/class/net/lo/mtu
65536
$ cat /sys/class/net/lo/address
00:00:00:00:00:00
```

`mtu` is the largest packet the interface sends, in bytes, and `address` is its hardware address, all zeros because `lo` isn't real hardware. You'll come back to these in the networking modules.

Browse a little with `ls`:

```bash
ls /sys/class/net
ls /sys/block
cat /sys/devices/system/cpu/online
```

The last file lists the CPUs that are switched on, as a range such as `0-7`. Many tools you've met, including `lsblk` and `lscpu`, are really just friendly readers of `/sys` and `/proc`.

> [!LIMITATION]
> This container sees the virtual machine's devices through `/sys`, but some parts are hidden or read-only for safety. `/sys/firmware` is empty, and nothing under `/sys` can be changed. On your own Linux machine, root can change some device settings there.

## What you learned

- `/proc` and `/sys` are pseudo-filesystems: the kernel creates their contents at the moment you read them, so files show size 0 and are always up to date.
- `/proc/meminfo`, `/proc/cpuinfo`, `/proc/uptime` and `/proc/loadavg` are where `free`, `lscpu`, `nproc` and `uptime` get their numbers.
- Every process has a folder `/proc/PID` with its name, command line, status and current directory, and `/proc/self` is the reader's own.
- `/proc/sys` holds kernel settings, and `/sys` shows devices, drivers and buses, one value per file.
