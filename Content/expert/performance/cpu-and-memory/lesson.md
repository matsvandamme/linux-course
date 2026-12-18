# CPU and memory

The previous lesson gave you a method; this one applies it to the two resources every program competes for. You'll generate load with `stress-ng`, read it with `vmstat`, `mpstat`, `pidstat` and `free`, and see something a plain `top` can't tell you: a container can be starved of CPU while the machine it runs on is almost idle.

This lesson uses the **limits lab**: a container restricted to half a CPU, 256 MiB of memory and 64 processes. The limits are not a nuisance here; they're the subject.

```console verify=output
$ cat /sys/fs/cgroup/cpu.max /sys/fs/cgroup/memory.max /sys/fs/cgroup/pids.max
50000 100000
268435456
64
```

> [!WARNING]
> A stress test can use every resource you give it. Keep `--timeout` short, and don't start more workers than you mean to: each one is a process, and the limit is 64 of them for the whole container (your shell and the monitoring tools count too).

## Making load with stress-ng

`stress-ng` generates controlled load. The options you need:

| Option | Meaning |
|---|---|
| `--cpu N` (`-c N`) | Start `N` workers that burn CPU |
| `--vm N --vm-bytes SIZE` | Start `N` workers that allocate and touch `SIZE` of memory each |
| `--timeout T` (`-t T`) | Stop after `T` (`10s`, `2m`) |
| `--metrics-brief` | Print a short summary of what each stressor achieved when it ends |

```bash
stress-ng --cpu 2 --timeout 10s --metrics-brief
```

Run it in one terminal (or in the background with `&`) and watch it from another. Everything below is a way to look at the same load from a different angle.

## vmstat: one line per second

`vmstat 1` prints a line every second, and the first line is the **average since boot**, so ignore it:

```bash
vmstat 1 5
```

| Group | Column | Meaning |
|---|---|---|
| procs | `r` | Runnable processes: running or waiting for a CPU |
| | `b` | Processes blocked, waiting for I/O to complete |
| memory | `swpd`, `free`, `buff`, `cache` | Swap used, idle memory, memory in buffers and in the page cache (KiB) |
| swap | `si`, `so` | Memory swapped in from, and out to, disk, per second |
| io | `bi`, `bo` | Blocks received from, and sent to, a block device, per second |
| system | `in`, `cs` | Interrupts and context switches per second |
| cpu | `us`, `sy`, `id`, `wa`, `st`, `gu` | Percent of CPU time: user, kernel, idle, waiting for I/O, stolen by the hypervisor, and guest |

Read it with USE in mind. **Utilisation** is `us + sy + st` (or 100 minus `id` and `wa`). **Saturation** for the CPU is `r` compared with the number of CPUs: more runnable processes than CPUs means some wait. For memory, saturation is **`si` and `so` above zero**: the kernel is moving pages to and from swap. For the disk, `b` and `wa` hint at waiting. Add `-w` for wider columns, and `-S M` to show memory in megabytes.

Remember whose numbers these are: `vmstat` reads `/proc/stat` and `/proc/meminfo`, so you see the whole Docker VM, not just this container. Start `stress-ng --cpu 1` in the container and `us` rises by one CPU's share of the VM's total, a small number on a VM with many CPUs.

## mpstat: one CPU at a time

The average hides imbalance. A single-threaded program that fully loads one of eight CPUs shows as 12.5% overall in `vmstat`. `mpstat` can show each CPU:

```bash
mpstat -P ALL 1 3
```

The `all` row is the average and the following rows are CPU 0, 1, 2 and so on; the columns are the fields of `/proc/stat` as percentages (`%usr`, `%nice`, `%sys`, `%iowait`, `%irq`, `%soft`, `%steal`, `%guest`, `%gnice`, `%idle`). `-P 0,1` selects specific CPUs. If one CPU is at 100% while the others idle, the program isn't parallel, and more CPUs won't help it.

## pidstat: who is using it

The system-wide tools tell you *that* something is busy; `pidstat` tells you *who*. Without options it reports CPU for processes that were active; choose other reports with flags, and add `-p PID` or `-C name` to select processes, and `-h` for one line per process:

```bash
pidstat 1 3                # CPU (same as -u)
pidstat -r 1 3             # memory: page faults, VSZ, RSS
pidstat -w 1 3             # context switches
pidstat -u -h -C stress-ng 1 3
```

`-u` shows `%usr`, `%system`, `%guest`, **`%wait`** and `%CPU`. `%wait` is the share of time the process spent *waiting to run*, which is exactly saturation. A process with 50% `%CPU` and 50% `%wait` wanted a whole CPU and got half.

`-r` shows `minflt/s` and `majflt/s` (minor page faults, which are resolved without disk I/O, and major faults, which need a read from disk), `VSZ` (virtual size) and `RSS` (resident set), in KiB. The Process internals module explains what those mean; here you only use them as measurements.

`-w` shows **context switches** per second, and the two kinds say different things:

| Column | What it counts |
|---|---|
| `cswch/s` (*voluntary*) | The task gave up the CPU itself: it slept, or blocked on I/O or a lock |
| `nvcswch/s` (*involuntary*) | The scheduler took the CPU away while the task still wanted it |

(The kernel counts a switch as voluntary when the task has left the run queue by blocking, and as involuntary when it was still runnable; see `__schedule()` in `kernel/sched/core.c`.) A program with thousands of voluntary switches is waiting a lot: for the network, the disk, or other threads. A program with many involuntary switches is competing for CPU time, a sign of saturation. The same numbers are in `/proc/PID/status`, as `voluntary_ctxt_switches` and `nonvoluntary_ctxt_switches`.

Three `pf-ticker` processes are running in your container. Each wakes from sleep over and over, but at a different rate. Find the one with the most voluntary context switches.

::exercise[who-is-chatty]

## CPU throttling: runnable, but not running

Your container's quota is `50000 100000`: 50,000 µs of CPU time per 100,000 µs period, which is half a CPU. Inside a period the container may use its whole quota on as many CPUs as it likes; once it has spent 50 ms of CPU time, the kernel **stops running its tasks until the next period starts**. The cgroup's `cpu.stat` keeps score:

```bash
cat /sys/fs/cgroup/cpu.stat
```

| Field | Meaning |
|---|---|
| `usage_usec`, `user_usec`, `system_usec` | CPU time used by every process in the cgroup, in microseconds |
| `nr_periods` | Enforcement periods that have elapsed |
| `nr_throttled` | Periods in which the cgroup used up its quota and was stopped |
| `throttled_usec` | Total time the cgroup's tasks spent stopped |

These counters only ever grow, since the container started. Try it: one worker wants a full CPU but is only allowed half.

```console verify=output
$ stress-ng --cpu 1 --timeout 3s >/dev/null 2>&1; awk '$1 == "nr_throttled" { print ($2 > 0 ? "throttled" : "not throttled") }' /sys/fs/cgroup/cpu.stat
throttled
```

While it runs, `pidstat -u -C stress-ng 1 3` shows about 50% `%CPU` and about 50% `%wait` for the worker, and `pidstat -w` shows involuntary switches: the worker is being paused, every period. In USE terms, that's saturation of a *quota*, not of the hardware. The VM's CPUs are nearly idle, so `vmstat` and `mpstat` look healthy, and nothing is "stolen". The container's own `cpu.pressure` file gives it away:

```console verify=output
$ cut -d' ' -f1 /sys/fs/cgroup/cpu.pressure
some
full
```

Its `some` and `full` lines rise while the container is throttled, because all its runnable tasks are stalled at once. Compare it with `/proc/pressure/cpu`, which describes the whole VM and has no reason to react to your container's quota.

> [!TIP]
> This is the classic "my container is slow but the host is idle" problem. Before you tune the application, look at `cpu.max` and at `nr_throttled` in `cpu.stat`. Raising the quota is often the whole fix. How the scheduler divides time between processes, and how to pin work to CPUs, is covered in Scheduling and CPU affinity.

Reproduce it. Run `stress-ng --cpu 2 --timeout 10s`, wait for it to finish, then record how many times the container has been throttled in total.

::exercise[throttle-it]

## Memory: free, available and the page cache

`free` summarises `/proc/meminfo`:

```console verify=output
$ free | awk 'NR == 1 { $1 = $1; print }'
total used free shared buff/cache available
```

| Column | Meaning |
|---|---|
| `total` | Usable memory (`MemTotal`) |
| `free` | Memory that isn't used for anything (`MemFree`) |
| `buff/cache` | Buffers plus the page cache and reclaimable slab memory (`Buffers`, `Cached` and `SReclaimable` in `/proc/meminfo`) |
| `available` | The kernel's estimate of how much memory could be given to a new program **without swapping** (`MemAvailable`) |
| `used` | `total` minus `available` |
| `shared` | Memory used mostly by tmpfs (`Shmem`) |

The first thing to unlearn is "free memory is what's left". Linux uses idle memory to cache file contents (the **page cache**), because unused RAM is wasted RAM; the kernel hands that cache back the moment a program needs it. A healthy, busy machine therefore has a tiny `free` and a large `buff/cache`. The number to watch is **`available`**: if it's small, memory is genuinely scarce. The Page cache and the OOM killer lesson looks at how the cache is reclaimed; here you only need to read the columns correctly.

For memory, apply USE like this:

| | What to read |
|---|---|
| **Utilisation** | `free` (`used` against `total`), and the cgroup's `memory.current` against `memory.max` |
| **Saturation** | Swapping (`si`/`so` in `vmstat`), `/proc/pressure/memory` and the cgroup's `memory.pressure`, and the `high` and `max` counters in `memory.events` |
| **Errors** | OOM kills: the `oom` and `oom_kill` counters in `memory.events` (`dmesg` isn't available here) |

Remember the two views. `free` shows the **VM's** memory (several gigabytes), but your container is limited to 256 MiB, and the cgroup counts the page cache against that limit as well. The files to read for your container are `memory.current` (bytes in use now) and `memory.stat`, which breaks the figure down: `anon` for memory belonging to programs and `file` for the page cache.

```console verify=output
$ awk '$1 == "anon" || $1 == "file" { print $1 }' /sys/fs/cgroup/memory.stat
anon
file
```

Everything `free` prints is derived by simple arithmetic from `/proc/meminfo`. You can do the same sums on a snapshot:

::exercise[decode-meminfo]

## What you learned

- `stress-ng` makes controlled load: `--cpu N` for CPU, `--vm N --vm-bytes SIZE` for memory, always with a short `--timeout`.
- `vmstat` gives the whole picture per second (ignore the first line); `mpstat -P ALL` shows each CPU; `pidstat` attributes use to processes, with `%wait` and `nvcswch/s` pointing to CPU contention.
- A container's CPU quota (`cpu.max`) makes its tasks wait even when the VM is idle: `nr_throttled` and `throttled_usec` in `cpu.stat`, plus `cpu.pressure`, are the evidence.
- In `free`, `available` matters more than `free`; `buff/cache` is mostly reclaimable, and a container's cgroup counts its page cache against its memory limit.
