# Page cache and the OOM killer

Linux tries to use all the memory it has. Whatever your programs don't need, the kernel fills with copies of files it might need again: the **page cache**. That's why `free` shows almost no free memory on a healthy machine, and why that's fine. The trouble starts when programs ask for more than exists: the kernel first reclaims cache, then swaps, and finally, as a last resort, kills a process. In this lesson you'll watch each stage in the **limits lab**, a container with a hard memory limit, and cause a real out-of-memory kill.

## The page cache

When a program reads a file, the kernel reads it from disk into pages of RAM and then copies from there. The next read finds the pages already in memory. Writes work the same way in reverse: they land in the cache as **dirty** pages and are written to disk later, by background **writeback**. The cache holds file data and filesystem metadata, and it makes repeated access to the same files many times faster.

Cache pages are **reclaimable**: a *clean* page (identical to the disk copy) can be dropped immediately and read again if needed; a dirty page must be written back first. So cache is "free memory in disguise". `free` shows it in the `buff/cache` column, and its `available` column estimates how much memory could be handed out without swapping:

```bash
free -m
```

Inside a container, `free` still reports the **whole VM's** memory and swap, not the container's limit. (It reads `/proc/meminfo`, which isn't container-aware here.) The container's own accounting is in its cgroup.

## Memory accounting in cgroup v2

The kernel charges memory to **cgroups**, and every container is one. The files in `/sys/fs/cgroup` (the kernel's *cgroup v2* interface) describe this container's limits and use. This lab starts the container with 256 MiB of memory; the numbers are in bytes:

```console verify=output
$ cat /sys/fs/cgroup/memory.max /sys/fs/cgroup/memory.swap.max /sys/fs/cgroup/pids.max
268435456
268435456
64
```

`memory.max` is the hard memory limit: 256 MiB. `memory.swap.max` is how much swap this cgroup may use, which Docker also sets to 256 MiB: when only `--memory` is given, a container may use as much swap as its memory setting (Docker's resource-constraints page). `pids.max` is the process limit. Read the values for yourself rather than assuming them, since a different lab or container setup would show different numbers.

The files you'll use most:

| File | Meaning |
|---|---|
| `memory.current` | Bytes charged to the cgroup right now: anonymous memory, page cache and kernel memory such as page tables |
| `memory.peak` | The highest `memory.current` has been |
| `memory.max` | The hard limit. When usage reaches it and can't be reduced, the OOM killer runs **in this cgroup** |
| `memory.high` | A soft limit: above it processes are throttled and pushed into reclaim, but nothing is killed |
| `memory.low`, `memory.min` | Protection for a cgroup's memory against reclaim (best-effort and hard) |
| `memory.swap.max` | Limit on swap use |
| `memory.events` | Counters of what has happened (see below) |
| `memory.stat` | Breakdown by kind of memory |

`memory.stat` has the line that matters for this lesson: `anon` is anonymous memory (heap, stack, `malloc`; it has no file behind it), and `file` is "memory used to cache filesystem data". Only the first can be saved by swapping; the second can simply be dropped or written back.

```bash
grep -E '^(anon|file|shmem|file_mapped|inactive_file|active_file) ' /sys/fs/cgroup/memory.stat
```

Watch the cache counter react to a file. This writes 32 MiB, checks that the `file` counter grew by that much, asks the kernel to evict the file's cached pages, and then reads the file back:

```console verify=output
$ cd ~/lessons/memory-pressure
$ file() { awk '/^file / { print $2 }' /sys/fs/cgroup/memory.stat; }
$ before=$(file); head -c 32M /dev/urandom > scratch.bin
$ awk -v d=$(( $(file) - before )) 'BEGIN { print (d >= 30 * 2^20) ? "written data sits in the cache" : "cache did not grow: " d }'
written data sits in the cache
$ sync; dd if=scratch.bin iflag=nocache count=0 status=none
$ awk -v d=$(( $(file) - before )) 'BEGIN { print (d < 2 * 2^20) ? "evicted: the cache shrank again" : "still cached: " d }'
evicted: the cache shrank again
$ cat scratch.bin > /dev/null
$ awk -v d=$(( $(file) - before )) 'BEGIN { print (d >= 30 * 2^20) ? "read back: cached again" : "not cached: " d }'
read back: cached again
$ rm scratch.bin
```

`sync` writes the dirty pages to disk first, because only clean pages can be dropped. `dd if=FILE iflag=nocache count=0` copies nothing but asks the kernel (with `posix_fadvise(DONTNEED)`) to discard the cached pages of that one file. It's the safe, per-file cousin of the system-wide `drop_caches` switch, which doesn't work here:

```console verify=output exit=2
$ sudo sh -c 'echo 1 > /proc/sys/vm/drop_caches'
sh: 1: cannot create /proc/sys/vm/drop_caches: Read-only file system
```

> [!NOTE]
> A **cold versus warm** read time comparison would be the classic demonstration, but it isn't reliable in this lab. The container's disk is a file inside Docker Desktop's VM, which the Mac's own cache sits under, so a "cold" read often comes from RAM one level down. Counting cache pages, as above, is exact.

::exercise[hot-and-cold]

## Swap

**Swap** is disk space used as slow overflow for **anonymous** memory: when RAM is short, the kernel can write rarely-used anonymous pages to swap and reuse their frames. File-backed pages never need swap, because their home is already the file. Swapping buys time at a high price: a process that touches a swapped-out page stops until the page is read back. How eagerly the kernel swaps rather than dropping cache is tuned by `vm.swappiness`.

The swap here belongs to the VM, shared by all of Docker's containers:

```bash
swapon --show
```

A cgroup is limited by its own `memory.swap.max` (and `memory.swap.current` shows its use). That's why this container's real ceiling is not 256 MiB but **memory plus swap, 512 MiB**. A process that allocates *and uses* 300 MiB has usually survived in our runs, because the kernel pushes part of it to swap (swap is the VM's, shared with every other container, so this isn't guaranteed). One that uses 600 MiB doesn't.

## Allocating is not using

Before provoking the OOM killer, a reminder from the previous lesson: reserving memory costs nothing until it's touched. This Python call asks for 600 MiB of zeroed bytes, more than the limit, and succeeds:

```console verify=output
$ python3 -c 'b = bytearray(600 << 20); print("survived")'
survived
```

The memory comes from zero pages that nobody has written to, so nothing is charged to the cgroup. Now do the same but write to every byte. Here the multiplication of a one-byte string forces Python to fill the whole 600 MiB:

```bash
python3 -c 'b = b"\x01" * (600 << 20)'
```

That one won't survive, as you'll see in a moment.

## Running out: the OOM killer

When a cgroup hits `memory.max`, the kernel works through three steps:

1. **Reclaim:** drop clean cache, write back dirty cache, swap out anonymous memory (up to `memory.swap.max`). The `max` counter in `memory.events` counts how often usage was about to exceed the limit.
2. **Throttle:** the allocating process waits while reclaim works.
3. **OOM kill:** if reclaim can't free enough, the **OOM killer** picks a victim among the cgroup's processes and sends it `SIGKILL`. It prefers the process whose death frees the most memory, adjusted by `oom_score_adj`: `/proc/PID/oom_score` shows the badness score, and a process may raise its own `oom_score_adj` (the range is -1000 to 1000) to volunteer as victim. An unprivileged process can lower it again only back to the value it started with: going below that needs `CAP_SYS_RESOURCE` (capabilities(7)). `memory.oom.group` can make the kernel kill the whole cgroup together instead of one process.

The kill is silent for the victim: `SIGKILL` can't be caught, so there's no chance to clean up. The shell reports the process's status as 128 + 9 = **137**. `memory.events` is the record, with these keys:

| Key | Meaning |
|---|---|
| `low`, `high` | Times the cgroup was reclaimed below `low` / throttled above `high` |
| `max` | Times usage was about to go over `memory.max` |
| `oom` | Times the limit was reached and an allocation was about to fail |
| `oom_kill` | Processes killed by an OOM killer in this cgroup |
| `oom_group_kill` | Times a whole-group kill happened |

All counters only ever grow. Compare before and after:

```console verify=output
$ before=$(awk '/^oom_kill / { print $2 }' /sys/fs/cgroup/memory.events)
$ bash -c 'python3 -c "b = b\"\\x01\" * (600 << 20)"; echo "exit status $?"' 2>/dev/null
exit status 137
$ after=$(awk '/^oom_kill / { print $2 }' /sys/fs/cgroup/memory.events)
$ echo "oom_kill went up by $((after - before))"
oom_kill went up by 1
```

The `bash -c` wrapper and `2>/dev/null` only hide the shell's own `Killed` notice, which contains a PID. In your terminal you'll see `Killed` and can read `$?` directly.

The normal evidence for an OOM kill on a Linux machine is the kernel log, which names the victim and prints a memory report. Here that's closed to you:

```console verify=output exit=1
$ dmesg
dmesg: read kernel buffer failed: Operation not permitted
```

Here `kernel.dmesg_restrict` is 1, so reading the kernel log needs the `CAP_SYSLOG` capability (syslog(2)), which this container doesn't have. The status 137 and the `oom_kill` counter tell the same story.

### Cgroup OOM versus global OOM

Everything above was a **cgroup OOM**: the limit was the container's `memory.max`, and only processes inside it were candidates. Other containers and the VM were unaffected. A **global OOM** happens when the whole machine runs out, with no cgroup limit left to blame: the kernel then ranks *all* processes by `oom_score` and kills the worst offender anywhere. Containers with a limit exist to turn what would be a global OOM into a contained one.

> [!WARNING]
> The OOM killer picks by size and score, not by blame: the victim can be a process that merely held a lot of memory. Keep experiments in this lab to one allocating process at a time, and don't leave one running (the 256 MiB limit also covers your shell and everything else in the container).

::exercise[record-an-oom-kill]

## What you learned

- The page cache keeps file data in RAM; clean cache is reclaimable, which is why `free` shows little free memory and still has plenty `available`.
- Memory is charged to cgroups: `memory.current`, `memory.max`, `memory.stat` (`anon` against `file`) and `memory.events` are the files to read. `free` shows the VM, not the container.
- Swap holds only anonymous pages; this container's ceiling is `memory.max` plus `memory.swap.max`.
- At the limit the kernel reclaims, throttles and finally OOM-kills inside the cgroup. The victim sees `SIGKILL` (status 137) and `memory.events` counts it in `oom_kill`.
- Allocating isn't using: untouched memory costs nothing, which is why overcommit works until the pages are actually written.
