# Disk I/O

Disks are the slowest part of a computer by orders of magnitude, so when a program waits, it's very often waiting for storage. This lesson teaches you to tell the three ways a disk can be "slow" apart, to read `iostat` and `pidstat -d`, to avoid the classic benchmarking trap with `dd`, and to describe a precise workload to `fio`.

## Three numbers, and a queue

Storage performance is described by three numbers that are easy to confuse:

| Number | Unit | What it says |
|---|---|---|
| **IOPS** | operations per second | How many separate reads and writes complete each second |
| **Throughput** (bandwidth) | bytes per second | How much data moves: IOPS multiplied by the block size |
| **Latency** | time per operation | How long one request takes, from submission to completion |

They answer different questions. Copying a large video is limited by throughput: big sequential blocks, few operations. A database answering small random lookups is limited by IOPS and, above all, latency: each lookup *waits* for its own read.

The link between them is the **queue depth**: how many requests are in flight at once. If one request takes 100 µs and the program submits one at a time (depth 1), it can't exceed 10,000 operations per second, however fast the device could be with more work. With 8 requests in flight, and a device that can serve them in parallel, the ceiling rises up to 80,000. The relation (concurrency equals rate times latency) is why a fast device can look slow to a program that never keeps it busy, and why latency rises when a device is saturated: requests wait in the queue before they're served.

## Buffered, direct, sync and async

A normal `write()` is **buffered**. The kernel copies your data into the **page cache** and returns at once; the page is now *dirty*, and the kernel writes it to the disk later. Your program never waited for the disk. Only `fsync()` (or opening the file with `O_SYNC`) makes a program wait until the data has reached the device. A normal `read()` is also served from the page cache when it can be, so reading the same file twice is fast the second time.

The dirty pages are visible while they wait:

```bash
grep -E '^(Dirty|Writeback):' /proc/meminfo
```

`Dirty` is memory waiting to be written back, and `Writeback` is memory being written right now.

**Direct I/O** (`O_DIRECT`) skips the page cache. Data goes straight between your buffer and the device. Databases use it when they do their own caching, and benchmarks use it so that they measure the *device* and not the memory.

**Synchronous** and **asynchronous** are about the *calling* side. A synchronous call (`read`, `pread`) blocks the thread until it completes, so each thread has at most one request in flight. An asynchronous interface (Linux's `libaio` and `io_uring`) lets a thread submit many requests and collect results later, which is the only way one thread can reach a high queue depth.

> [!LIMITATION]
> The disk in this lab is virtual. Docker Desktop's Linux VM sees a virtual disk (`vda`, plus a second one, `vdb`) backed by a disk image on your Mac, which the host may cache as well. Even with direct I/O you may see speeds no physical SSD could reach. Don't treat the numbers as hardware facts; use them to compare one run with another, and to learn what the tools report.

Where your files live matters for what's measured. In this container:

```console verify=output
$ findmnt -n -o FSTYPE /
overlay
$ findmnt -n -o FSTYPE -T ~
ext4
$ findmnt -n -o FSTYPE /dev/shm
tmpfs
```

The root filesystem is `overlay` (the container's layers, stored on the VM's disk), `/home/learner` is a Docker volume with an ordinary `ext4` filesystem on the same virtual disk, and `/dev/shm` is `tmpfs`, which lives in RAM and never touches a disk. For disk tests, use files under your home directory.

## iostat: the device's point of view

`iostat -x` reports per device. Take samples a second apart, and skip the first report, which is the average since boot:

```bash
iostat -xy 1 5       # -x extended, -y skip the since-boot report
iostat -xz -d 1 3    # -z hides devices with no activity, -d omits the CPU part
iostat -x -y vda 1   # one device
```

| Column | Meaning |
|---|---|
| `r/s`, `w/s` | Read and write requests completed per second (after merging adjacent ones): the **IOPS** |
| `rkB/s`, `wkB/s` | Kilobytes read and written per second: the **throughput** |
| `rrqm/s`, `wrqm/s` | Requests merged per second before being sent to the device |
| `r_await`, `w_await` | Average time in milliseconds for a read or write to be served, queue time included: the **latency** |
| `rareq-sz`, `wareq-sz` | Average request size in kilobytes |
| `aqu-sz` | Average queue length: how many requests were waiting or in service, **queue depth** as seen by the kernel |
| `%util` | The share of time the device had requests in progress |

In USE terms, `%util` is **utilisation**, and `aqu-sz` and the `await` columns show **saturation**. Be careful with `%util`: it says the device was busy, not that it was out of capacity. As the manual puts it, for devices serving requests in parallel, such as RAID arrays and modern SSDs, it doesn't reflect their performance limits. A virtual disk is no different. A device at 100% with a queue length of 1 and low `await` may have room to spare; a device at 30% with a long queue and high `await` doesn't.

Where does `iostat` get its numbers? From `/proc/diskstats`, one line per device, with cumulative counters:

```console verify=output
$ awk '{ print NF }' /proc/diskstats | sort -u
20
```

Three fields identify the device (major number, minor number, name) and 17 counters follow. The ones `iostat` needs for reads and writes:

| Field # | Counter |
|---|---|
| 1 | reads completed |
| 3 | sectors read |
| 4 | milliseconds spent reading |
| 5 | writes completed |
| 7 | sectors written |
| 8 | milliseconds spent writing |
| 9 | I/Os currently in progress |
| 10 | milliseconds spent doing I/O |
| 11 | weighted milliseconds spent doing I/O (summed over all in-flight requests) |

(Field numbers are counted after the device name, as in the kernel's `iostats` documentation; in the file, add 3 for the columns.) A sector in these counters is always 512 bytes; you can check by writing 8 MiB with direct I/O and watching field 7 grow by 16,384. `iostat` takes two readings and divides by the interval: `w/s` is the change in field 5 per second, `wkB/s` is the change in field 7 divided by two (sectors to KiB, then per second), `w_await` is the change in field 8 divided by the change in field 5, and `%util` is the change in field 10 divided by the interval. Do the same by hand:

::exercise[read-diskstats]

## pidstat -d: who is doing the I/O

`iostat` says the disk is busy; `pidstat -d` says which process caused it:

```bash
pidstat -d 1 5
pidstat -d -C fio 1 5     # only processes whose name contains "fio"
```

It prints `kB_rd/s` and `kB_wr/s` (kilobytes the task has caused, or will cause, to be read from or written to disk per second), `kB_ccwr/s` (writes cancelled before they happened, for example by truncating a file whose dirty pages hadn't been written yet) and `iodelay` (the block I/O delay of the task, in clock ticks).

Two cautions. First, a process that writes through the page cache is charged for the data it *dirties*, which can be well before the disk sees it. Second, the per-task numbers come from `/proc/PID/io`, which you can only read for your own processes, so run `pidstat` as the same user as the process (or you'll see nothing).

Processes waiting for a disk show up in two other places you already know. They sit in state **`D`** (uninterruptible sleep) in `top` and `ps`, and they count toward the load average, even though they use no CPU. The pressure files measure the same waiting: `/proc/pressure/io` for the VM and `io.pressure` in your container's cgroup, and `io.stat` there lists bytes and operations per device (as `major:minor`; on this VM the root disk `vda` is `254:0`).

## dd: quick, and often misleading

`dd` copies blocks from an input to an output, and is the quickest way to write a file of a known size:

```bash
dd if=/dev/zero of=~/lessons/io/test.bin bs=1M count=256
```

`if=` and `of=` are the input and output, `bs=` the block size, `count=` the number of blocks. When it ends, dd prints how fast it was, and that number is **mostly the speed of copying into the page cache**: dd stops the clock when the last `write()` returns, not when the data is on the disk. Two options change what's measured:

| Option | Effect |
|---|---|
| `conv=fdatasync` | Physically write the output file's data before finishing (dd calls `fdatasync` at the end), so the time includes flushing the cache |
| `oflag=direct` | Use direct I/O for the output, bypassing the page cache |

`status=none` hides the statistics, and `status=progress` shows them live. For reading, `dd if=file of=/dev/null bs=1M` is fast the second time because the file is now cached, which is also why a file smaller than RAM tells you little about the disk.

```console verify=output
$ dd if=/dev/zero of=~/dd-test.bin bs=1M count=4 conv=fdatasync status=none && stat -c %s ~/dd-test.bin && rm ~/dd-test.bin
4194304
```

## fio: describe the workload

`dd` can only do one thing: stream bytes one way. Real applications read and write in particular sizes, orders and depths. **fio** (the Flexible I/O tester) reproduces any of them from a *job file*. It uses the INI format: a `[global]` section holds defaults and each other section is a job. Lines starting with `;` or `#` are comments, and an option without a value (such as `time_based`) is a flag.

```text
[global]
ioengine=libaio
direct=1
bs=4k
iodepth=8
runtime=5
time_based

[random-read]
rw=randread
size=64m
filename=/home/learner/lessons/io/fio-data.bin
```

The options that matter most:

| Option | Meaning |
|---|---|
| `rw` | The pattern: `read`, `write` (sequential), `randread`, `randwrite`, `randrw` (random mix) |
| `bs` | Block size per I/O (default 4k) |
| `size` | Total amount of I/O per job: the size of the file fio creates |
| `filename` | The file or device to use |
| `ioengine` | How I/O is issued: `psync` (plain `pread`/`pwrite`, the default), `sync` (`read`/`write`), `libaio` (Linux native asynchronous I/O) |
| `iodepth` | Requests to keep in flight against the file |
| `direct` | `1` uses non-buffered I/O, usually `O_DIRECT` |
| `runtime`, `time_based` | Stop after a time limit; `time_based` keeps going for that long even if the file has been covered |
| `numjobs` | Run this many clones of the job |

Three details explain most fio surprises, and you can see them on this system:

- **`iodepth` only matters for asynchronous engines.** With `psync` fio prints a note that the queue depth will be capped at 1.
- **Queueing needs direct I/O.** fio's manual says that Linux may only support queued behaviour of `libaio` with non-buffered I/O. With `direct=0` the writes land in the page cache and you're benchmarking memory. So an asynchronous test normally pairs `ioengine=libaio` with `direct=1`.
- **`io_uring` is not available.** It's the newer asynchronous engine, but selecting it here fails with *Operation not permitted*. Docker's default seccomp filter doesn't allow the `io_uring_setup` system call, a limit you'll meet again in the last lesson.

Run a job with `fio job.fio`; `--output-format=json` produces machine-readable results; `--parse-only` checks that the job file is valid without doing any I/O:

```console verify=output
$ printf '[probe]\nrw=randread\nbs=4k\nsize=1m\n' > ~/probe.fio && fio --parse-only ~/probe.fio && echo parsed && rm ~/probe.fio
parsed
```

In the report, look for these lines: `IOPS=` and `BW=` (the first two numbers), the completion latency `clat` with its **percentiles** (the 99th percentile is what the unluckiest 1% of requests saw, usually far worse than the average), `IO depths` (the queue depth fio really achieved) and, at the end, the device utilisation. Watch `iostat -x 1` in a second terminal while fio runs; you should see `r/s` or `w/s` and `aqu-sz` climb with `iodepth`.

> [!WARNING]
> fio really writes the data. Keep `size` modest, put the file in your home directory (not `/dev/shm`, which is RAM and counts against the container's memory), and delete it afterwards.

Describe a workload by writing a job file:

::exercise[fio-job-file]

## What you learned

- IOPS, throughput and latency are different; throughput is IOPS times block size, and the queue depth connects latency to IOPS.
- Normal writes go to the page cache and return at once; `fsync` and `O_DIRECT` are what make a program (or a benchmark) wait for the device. `dd` measures the cache unless you add `conv=fdatasync` or `oflag=direct`.
- `iostat -x 1` gives per-device IOPS, throughput, `await` and `aqu-sz` (use `-y` to skip the since-boot report) and it just divides changes in `/proc/diskstats`; `pidstat -d` attributes I/O to processes.
- fio's job files pin down the pattern, block size, engine, queue depth and directness of a workload. `iodepth` needs an asynchronous engine, and `libaio` needs `direct=1` to queue for real.
