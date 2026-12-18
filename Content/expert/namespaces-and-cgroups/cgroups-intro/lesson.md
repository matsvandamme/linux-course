# cgroup v2 hierarchy

Namespaces decide what a process can see. **Control groups**, or cgroups, decide how much it can *use*: how much memory, how much CPU time, how many processes. When you run `docker run --memory 256m`, Docker doesn't do anything clever at run time. It writes a number into a file, and the kernel enforces it. In this lesson you'll read those files in your own container.

This lab runs with the limits `--memory 256m --cpus 0.5 --pids-limit 64`, so there's something to read.

## A tree of groups, controlled through files

cgroups(7) defines a cgroup as a group of processes whose resource use the kernel can limit and monitor. They form a tree, and the tree is a filesystem: a directory is a cgroup, creating a directory creates a group, and the files in it are the controls. There's no special command and no system call to learn. You use `cat`, `echo` and `mkdir`.

Modern kernels (and this one) use **cgroup v2**, the *unified hierarchy*: there's a single tree, and every process is in exactly one cgroup of it. (The old v1 had a separate tree per resource type.) Check what is mounted:

```console verify=output
$ stat -fc %T /sys/fs/cgroup
cgroup2fs
$ findmnt -no FSTYPE /sys/fs/cgroup
cgroup2
$ findmnt -no OPTIONS /sys/fs/cgroup | cut -d, -f1
ro
```

It's mounted **read-only** in this container, so you can read all of it but change nothing. (The lesson on creating cgroups uses a lab where you can remount it.)

## Which cgroup are you in?

```console verify=output
$ cat /proc/self/cgroup
0::/
```

The format is `hierarchy-ID::path`. The `0` means "the v2 hierarchy", and the path is `/`. That looks like the top of the tree, but it isn't. Docker started the container with a private **cgroup namespace**: the container's own cgroup is shown as the root, and everything above it is hidden. On the VM the real path would be longer, with the container's id in it. That's why `/sys/fs/cgroup` here contains files like `memory.max` and `cpu.max`: on a full host the true top-level cgroup has no limits, but yours is a child of it with limits set.

Each cgroup directory lists the PIDs that belong to it in `cgroup.procs`, and your shell is one of them:

```console verify=output
$ grep -qx $$ /sys/fs/cgroup/cgroup.procs && echo "my shell is in this cgroup"
my shell is in this cgroup
$ find /sys/fs/cgroup -mindepth 1 -type d | wc -l
0
```

There are no sub-directories, so no child cgroups: every process of the container lives in this one group.

## Controllers: who can limit what

A **controller** is a kernel component that manages one kind of resource. The ones the kernel offers to this cgroup are in `cgroup.controllers`:

```console verify=output
$ tr ' ' '\n' < /sys/fs/cgroup/cgroup.controllers | grep -E '^(cpu|memory|pids)$'
cpu
memory
pids
```

(There are more: `io`, `cpuset`, `hugetlb`, `rdma`, depending on the kernel.) A controller's files appear in a cgroup directory with the controller's name as a prefix: `cpu.max`, `memory.max`, `pids.max`. Whether a *child* cgroup gets the controllers depends on the parent's `cgroup.subtree_control`. It's empty here, and the lesson on creating cgroups explains why that matters:

```console verify=output
$ wc -c < /sys/fs/cgroup/cgroup.subtree_control
0
```

## The three limits Docker set

```console verify=output
$ cd /sys/fs/cgroup
$ cat memory.max pids.max cpu.max
268435456
64
50000 100000
```

| Docker option | File | Value here | Meaning |
|---|---|---|---|
| `--memory 256m` | `memory.max` | `268435456` | Hard limit in bytes: 256 × 1024 × 1024 |
| `--pids-limit 64` | `pids.max` | `64` | At most 64 processes (and threads) in the group |
| `--cpus 0.5` | `cpu.max` | `50000 100000` | 50 000 µs of CPU time per 100 000 µs period |

The numbers matter in the kernel, not in Docker. `docker run` calculates them and the container runtime writes them.

### cpu.max: quota and period

`cpu.max` holds two numbers, `$MAX $PERIOD`. In every period of `$PERIOD` microseconds, the group may use up to `$MAX` microseconds of CPU time, added up over all its processes and CPUs. `50000 100000` means 0.5 CPU: half of one CPU's time. `200000 100000` would be two full CPUs. The word `max` as the first number means no limit (the default is `max 100000`). When the group has used its quota, the kernel stops running its processes until the next period starts: that's **throttling**, and the next lesson shows how to see it.

There's a second CPU control that works differently. `cpu.weight` (default `100`, range 1 to 10000) is a *relative* share used only when CPUs are contended: a cgroup with weight 200 gets twice the time of a sibling with weight 100, but gets everything when it's alone. Docker's `--cpu-shares` option is converted into a weight (its default of 1024 becomes 100).

```console verify=output
$ cat /sys/fs/cgroup/cpu.weight
100
```

::exercise[decode-cpu-max]

### Memory: max, high, current

- `memory.current` is the memory the group is using now (it includes the page cache).
- `memory.max` is the hard limit. When the group would go over it, the kernel first tries to reclaim memory, and if that fails it starts the **OOM killer** inside the group.
- `memory.high` is a softer limit (default `max`, so unset). Going over it never invokes the OOM killer: the group's processes are slowed down and forced to reclaim memory. It is meant for a supervisor that watches the group.
- `memory.swap.max` limits swap. It's `268435456` here too: when you set `--memory` and not `--memory-swap`, Docker lets the container use the same amount of swap again.

```console verify=output
$ cat /sys/fs/cgroup/memory.high
max
$ echo $(( $(cat /sys/fs/cgroup/memory.max) / 1024 / 1024 )) MiB
256 MiB
```

### Processes: pids.max

`pids.max` caps how many processes and threads the group may contain. `pids.current` is the count now. When the cap is reached, `fork()` and `clone()` fail with `EAGAIN` and the programs get an error ("Resource temporarily unavailable"). Nothing is killed.

### I/O: io.max

`io.max` limits disk throughput per device, one line per device: `8:0 rbps=1048576 wbps=1048576 riops=max wiops=max`, where `8:0` is the device's major and minor number. It's empty here because Docker was given no I/O options. Docker's `--device-read-bps` and `--device-write-bps` are the options that would fill it (for example `--device-write-bps /dev/vda:1mb` writes a `wbps=1048576` entry).

## Counters: what happened so far

Besides the limits, the groups keep **statistics** and **event counters**:

```console verify=output
$ cut -d' ' -f1 /sys/fs/cgroup/pids.events
max
$ grep -E '^(usage_usec|nr_periods|nr_throttled|throttled_usec) ' /sys/fs/cgroup/cpu.stat | cut -d' ' -f1
usage_usec
nr_periods
nr_throttled
throttled_usec
```

- `pids.events` has one counter, `max`: the number of times the group's process count hit `pids.max`.
- `memory.events` counts `low`, `high`, `max` (usage was about to pass `memory.max`), `oom` and `oom_kill` (processes the OOM killer killed).
- `cpu.stat` has `usage_usec` (CPU time used), `nr_periods` (periods that have run), `nr_throttled` (how many of them hit the quota) and `throttled_usec` (total time spent waiting).

The next lesson triggers each of them on purpose.

> [!NOTE]
> The kernel's own documentation, `Documentation/admin-guide/cgroup-v2.rst`, describes every file. The files above are `memory.current`, `memory.max`, `memory.high`, `memory.events`, `pids.current`, `pids.max`, `pids.events`, `cpu.max`, `cpu.weight`, `cpu.stat` and `io.max`. When you meet a new controller, read its section there.

::exercise[container-limits]

## What you learned

- cgroup v2 is one tree mounted at `/sys/fs/cgroup`, where directories are groups and files are controls and counters. A process is in one cgroup; `/proc/self/cgroup` tells which.
- A cgroup namespace makes the container's own cgroup look like the root, which is why this container sees `memory.max` and `cpu.max` at the top.
- Docker's `--memory`, `--cpus` and `--pids-limit` are written to `memory.max`, `cpu.max` (as quota and period) and `pids.max`.
- `cpu.max` throttles (CPU time per period), `memory.max` ends in an OOM kill, and `pids.max` makes `fork` fail. `cpu.weight` and `memory.high` are softer, relative controls.
- The `.events` and `cpu.stat` files count what each limit did.
