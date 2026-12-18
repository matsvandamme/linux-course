# Memory, disks and CPUs

Before you install something big, start a heavy job or go hunting for why a machine feels slow, you want three numbers: how much memory is left, how much disk space is left, and how many CPUs there are. This lesson shows the standard tools for each, and how to read the one column most people get wrong.

## Memory: free

`free` reports the system's memory. Add `-h` (*human-readable*) to get units instead of a wall of kibibytes:

```bash
free -h
```

You get a header and two rows, `Mem:` for RAM and `Swap:` for swap space. The units are powers of 1024: `Mi` is a mebibyte (1024 × 1024 bytes) and `Gi` a gibibyte. Use `-m` for plain numbers in MiB, which is easier to compare. The columns:

| Column | Meaning |
|---|---|
| `total` | All the usable RAM: the physical memory minus a little the kernel reserves for itself. |
| `used` | Memory that's in use and can't simply be handed out: `total` minus `available`. |
| `free` | Memory that holds nothing at all. |
| `shared` | Memory used by in-memory filesystems (*tmpfs*) and shared between processes. |
| `buff/cache` | Memory the kernel is using to cache disk data. |
| `available` | The kernel's estimate of how much memory new programs could get **without swapping**. |

### Free is not the same as available

On a healthy machine that has been running for a while, `free` is often small and `buff/cache` large. That isn't a problem: it's Linux using spare memory well.

Every time a program reads a file, the kernel keeps a copy of that data in RAM, the **page cache**, because reading RAM is far faster than reading a disk. Unused RAM would be wasted, so the kernel lets the cache grow into it. When a program needs memory, the kernel drops cached data that nobody is using and hands the space over.

So the question "how much memory do I have left?" is answered by `available`, not `free`. `available` counts the free memory **plus** the cache and other kernel memory that can be reclaimed, minus what the kernel must keep. It's usually a bit less than `free` + `buff/cache`, because some cached data is in use and can't be dropped.

> [!WARNING]
> The classic mistake is to look at `free`, see a small number and conclude the machine is out of memory. Look at `available`. A machine is short of memory when `available` is small and swap use keeps growing.

**Swap** is disk space the kernel can move rarely used memory to when RAM runs short. A little swap in use is normal. Heavy, growing swap use makes everything slow, because the disk is much slower than RAM.

`free` doesn't measure anything itself. It reads `/proc/meminfo`, a file the kernel generates, which you'll explore in the next lesson.

::exercise[read-free]

## Disk space: df

`df` (*disk free*) lists each mounted filesystem with its size and how much of it is used. `-h` again picks readable units:

```bash
df -h
```

The columns:

| Column | Meaning |
|---|---|
| `Filesystem` | Where the data lives: a disk partition such as `/dev/vda1`, or a special kind such as `tmpfs` (in RAM) or `overlay` |
| `Size` | The filesystem's total size |
| `Used` | Space taken by files |
| `Avail` | Space still available to ordinary users |
| `Use%` | How full the filesystem is, as a percentage |
| `Mounted on` | The directory where this filesystem appears in the tree |

Give `df` a path to see only the filesystem that holds it, which is the quickest way to answer "is there room here?":

```bash
df -h ~
df -h /
```

`Size` is usually more than `Used` plus `Avail`. On ext4, Linux's usual filesystem, about 5% of the space is reserved by default for the root user, so the system can still write its logs when ordinary users have filled the disk.

In this container, `/` is an `overlay` filesystem: Docker stacks the image's read-only layers and a writable layer for your changes into one tree. Your home directory is stored separately, on a Docker volume, so it shows up as its own line. Both live on the virtual machine's disk, so their sizes match.

> [!TIP]
> `df` answers "how much space is left?". To find out *what* is using the space, you need `du`, which you'll meet in the Storage module.

::exercise[home-space]

## CPUs: nproc and lscpu

`nproc` prints the number of processing units available to you, a single number that's handy in scripts:

```bash
nproc
```

`lscpu` describes the processors in detail:

```bash
lscpu
```

The lines to look at first:

- **Architecture**: the instruction set, the same as `uname -m`.
- **CPU(s)**: how many logical CPUs the kernel can schedule work on.
- **Thread(s) per core** and **Core(s) per socket** (or *per cluster*): how those logical CPUs are made. With *simultaneous multithreading*, one physical core appears as two CPUs.
- **Vendor ID** and **Model name**: who made the processor and which model it is. In a virtual machine some of these may be missing or show `-`.
- **Flags**: the special instructions the CPU supports.

`CPU(s)` is the number to compare the load average with, as the previous lesson explained: a load of 4 is busy for a 4-CPU machine and relaxed for a 16-CPU one.

::exercise[count-cpus]

> [!NOTE]
> `free`, `nproc` and `lscpu` describe the **virtual machine** that Docker Desktop runs, because they ask the kernel, and the kernel is shared. The app also gives this container limits of its own (normally 1 GiB of memory and two CPUs' worth of computing time), enforced by a kernel feature called *control groups*. Those limits don't appear in these tools. You can peek at them with `cat /sys/fs/cgroup/memory.max` and `cat /sys/fs/cgroup/cpu.max`, and the Expert level explains them properly.

## Block devices: lsblk

`lsblk` (*list block devices*) shows disks and the partitions on them as a tree:

```bash
lsblk
```

A **block device** is storage the kernel reads and writes in fixed-size blocks: a disk, an SSD, a USB stick or a partition on one of them. The columns:

| Column | Meaning |
|---|---|
| `NAME` | The device name. Its file is `/dev/NAME`. Partitions are indented under their disk, such as `vda1` under `vda`. |
| `MAJ:MIN` | The numbers the kernel uses to identify the device |
| `RM` | `1` for removable media |
| `SIZE` | The device's size |
| `RO` | `1` if the device is read-only |
| `TYPE` | `disk`, `part` (partition), `rom` (an optical drive) and others |
| `MOUNTPOINTS` | Where it's mounted, if anywhere |

On Docker Desktop you'll typically see the virtual machine's disk `vda` with one partition, `vda1`. Its mount points are odd: single files such as `/etc/hosts` instead of a directory, because Docker places those few files into the container from the virtual machine's disk. You may also see a list of `nbd` devices of size `0B`, which are unused network block devices. On an ordinary computer you'd see disks such as `sda` or `nvme0n1` with partitions mounted on `/`, `/boot` and so on.

## What you learned

- `free -h` shows memory. `available`, not `free`, tells you how much new programs can use, because the page cache gives memory back when it's needed.
- `df -h` shows each filesystem's size, use and free space, and `df -h path` shows the one holding that path.
- `nproc` counts the CPUs you can use, and `lscpu` describes them.
- `lsblk` shows disks and partitions as a tree.
- In a container, these tools describe the shared virtual machine, not the container's own limits.
