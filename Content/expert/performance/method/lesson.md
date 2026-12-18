# A method for performance work

"The server is slow" is a symptom, not a diagnosis. The usual reaction is to open `top`, stare at whatever is biggest, and start tuning. That finds *something* every time, and it's often the wrong thing. This lesson gives you a method, and the vocabulary to read what Linux reports about CPU, memory and disks. The next lessons use the method on each resource, then on individual programs.

## Start with the questions

Before you measure anything, pin down the problem:

- What is slow, exactly? A request, a build, the whole machine? How do you measure it, and what number would count as "fixed"?
- Since when, and what changed around then?
- Is it always slow, or only under some load?

Tools only answer questions you already know how to ask. The method below gives you a short list of questions that works for any resource on any machine.

## The USE method

Brendan Gregg's **USE method** says: *for every resource, check utilisation, saturation and errors.* The three words have precise meanings:

| Term | Meaning |
|---|---|
| **Utilisation** | How busy the resource is: the average time it was busy servicing work. |
| **Saturation** | How much extra work it has that it can't service yet, usually sitting in a queue. |
| **Errors** | The count of error events. |

A **resource** is any physical component: CPUs, memory capacity, network interfaces, storage devices, and the controllers and interconnects between them. The method is meant for the *start* of an investigation, to find systemic bottlenecks quickly. It doesn't replace deeper analysis; it tells you where to dig.

The distinction between the first two matters. A CPU can be 100% utilised with nothing waiting (it's just busy), or 100% utilised with twenty threads queuing for it (saturated: work is being delayed). A disk can be 100% busy with an empty queue, which is fine, or have a long queue and slow responses, which isn't. Errors are the cheapest to check and the most often forgotten: a dying disk or a flapping network card makes everything slow while every utilisation graph looks normal.

## Load average: a number everyone reads wrongly

The first thing most people look at is the **load average**: three numbers shown by `uptime`, `top` and `/proc/loadavg`. They're the load over roughly the last 1, 5 and 15 minutes:

```bash
uptime
cat /proc/loadavg
```

`/proc/loadavg` has five fields: the three load averages, then `running/total` (the number of currently runnable kernel scheduling entities, and how many exist), and the PID most recently created:

```console verify=output
$ awk '{ print NF " fields; field 4 looks like " ($4 ~ /^[0-9]+\/[0-9]+$/ ? "running/total" : "?") }' /proc/loadavg
5 fields; field 4 looks like running/total
```

What do the first three count? On Linux, the **tasks that are running or waiting for a CPU (state `R`), plus tasks in uninterruptible sleep (state `D`)**, which are usually waiting for disk I/O (or sometimes a lock inside the kernel). That makes it a *system* load, not a CPU load. A machine whose CPUs are idle can have a high load average because many processes are stuck waiting on a slow disk. In the exercise below, one of the workers uses almost no CPU, yet you'll regularly catch it in that state.

Two more things to know:

- They're **exponentially damped moving averages**, updated about every five seconds, not true averages over a window. After a single CPU-bound thread has run for one minute on an idle machine, the "1-minute" figure is about 0.6, not 1.0.
- A load of 8 means different things on different machines, and "load above the CPU count means trouble" is a rule of thumb at best. Gregg's own conclusion is that the greatest value of the three numbers is as a *relative* comparison with themselves: is the load rising (1-minute above 15-minute) or falling? Then you use utilisation and saturation to find out *why*.

> [!NOTE]
> The load average here is the Docker VM's, shared by every container on your Mac, and so are the CPU percentages in `top`, `vmstat` and `mpstat`. `top` lists only the few processes of *your* container (it has its own PID namespace), yet the load average above it counts every task in the VM.

## Where do the CPU cycles go?

Every CPU tool starts from the kernel's counters in the first line of `/proc/stat`. Take two readings a few seconds apart, subtract, and divide each column by the total. The columns are times in units of `USER_HZ`, normally 1/100 of a second:

```console verify=output
$ getconf CLK_TCK
100
```

| # | Field | Time spent... |
|---|---|---|
| 1 | `user` | running normal user-space code |
| 2 | `nice` | running niced (low priority) user-space code |
| 3 | `system` | running kernel code for processes (system calls, page faults) |
| 4 | `idle` | with nothing to run |
| 5 | `iowait` | idle, with a task waiting for I/O to complete |
| 6 | `irq` | servicing hardware interrupts |
| 7 | `softirq` | servicing software interrupts |
| 8 | `steal` | waiting for the hypervisor to run this virtual CPU |
| 9 | `guest` | running a virtual CPU for a guest operating system |
| 10 | `guest_nice` | running a niced guest |

`top` shows these as `us`, `ni`, `sy`, `id`, `wa`, `hi`, `si` and `st`; `vmstat` as `us`, `sy`, `id`, `wa`, `st`; `mpstat` as `%usr`, `%nice`, `%sys`, `%iowait`, `%irq`, `%soft`, `%steal` and so on.

Three details trip people up:

- **`iowait` is a kind of idle time.** It isn't the CPU waiting; it's a *task* waiting while that CPU has nothing else to run. The kernel documentation itself warns that the number isn't reliable, especially on multi-core machines. High `wa` suggests a storage question; it doesn't prove one.
- **Guest time is counted twice.** When the machine runs a virtual CPU for a guest, the kernel adds the time to `guest` *and* to `user` (or `nice` for a niced guest; see `account_guest_time` in the kernel's `kernel/sched/cputime.c`). So when you need the total, add only the first eight columns.
- **System time is not "bad".** Heavy `sy` simply means the work is in the kernel, which for I/O-bound programs is normal. Look at *what* system calls cause it; the strace lesson does that.

::exercise[read-proc-stat]

## Steal: when the hypervisor says no

Docker Desktop runs your containers in a Linux virtual machine. That VM's CPUs are virtual: the hypervisor on your Mac decides when each one actually gets a physical core. When the Mac is busy and a virtual CPU wants to run but can't, the guest kernel books the wait as **steal** (`st` in `top` and `vmstat`, `%steal` in `mpstat`).

Steal is evidence that the slowness is *outside* your VM. Optimising your program won't help; closing something on the Mac, or giving the VM more CPUs, might. In this lab it normally reads `0.0`.

A container has a similar-looking but different effect: if its cgroup has a CPU quota, the kernel pauses its tasks when the quota is spent, even though a core is free. That shows up as *throttling* in the container's own `cpu.stat` file, not as steal. The next lesson shows it happening.

## Pressure stall information

Utilisation is easy to measure; saturation is harder. Modern kernels measure it directly with **pressure stall information** (PSI): how much of the time tasks were *stalled* waiting for CPU, memory or I/O.

```bash
cat /proc/pressure/cpu
cat /proc/pressure/memory
cat /proc/pressure/io
```

Each file has a `some` line and a `full` line:

```console verify=output
$ cut -d' ' -f1 /proc/pressure/memory
some
full
```

- **some**: the share of time in which *at least one* task was stalled on that resource.
- **full**: the share of time in which *all* non-idle tasks were stalled at once. Nothing useful was getting done. (For the CPU, `full` is undefined at system level and always reads zero.)
- `avg10`, `avg60` and `avg300` are percentages averaged over the last 10, 60 and 300 seconds, so you can see a spike and a trend. `total` is the cumulative stall time in microseconds.

Any pressure above zero means tasks were delayed by that resource, which is saturation. It's the best single number to watch, and it exists both system-wide (`/proc/pressure/*`, the VM's view) and for each cgroup (`cpu.pressure`, `memory.pressure` and `io.pressure` in the container's cgroup directory).

## Whose numbers are they?

Everything above reads files that belong either to the VM or to your container:

| The VM's view (shared by every container) | The container's view |
|---|---|
| `/proc/loadavg`, `uptime` | `/sys/fs/cgroup/cpu.stat`, `cpu.max` |
| `/proc/stat` (`top`, `vmstat`, `mpstat`) | `/sys/fs/cgroup/memory.current`, `memory.max`, `memory.stat` |
| `/proc/meminfo` (`free`) | `/sys/fs/cgroup/cpu.pressure`, `memory.pressure`, `io.pressure` |
| `/proc/diskstats` (`iostat`), `/proc/pressure/*` | the processes you can list (`ps`, the task list in `top`) |

The distinction matters because the container may have limits the VM doesn't. Your lab container is created with a CPU quota and a memory limit, readable from the cgroup files. In the standard lab:

```console verify=output
$ cat /sys/fs/cgroup/cpu.max
200000 100000
$ cat /sys/fs/cgroup/memory.max
1073741824
```

`cpu.max` holds `quota period` in microseconds: this container may use 200,000 µs of CPU time in every 100,000 µs period, which is two CPUs' worth, however many CPUs the VM has. `memory.max` is the memory limit in bytes (1 GiB). A tool like `nproc` or `top` still shows every CPU of the VM, so don't use them to infer what your container can use.

## A USE checklist for this container

Here is the method turned into questions you can answer with what's installed (`procps`, `sysstat`, and the kernel's own files):

| Resource | Utilisation | Saturation | Errors |
|---|---|---|---|
| **CPU** | `vmstat 1` (`us`+`sy`+`st`), `mpstat -P ALL 1`, `pidstat 1`, `top` | `vmstat 1` `r` column against the CPU count; `/proc/pressure/cpu`; `pidstat` `%wait`; `nr_throttled` in `cpu.stat` | none visible without `perf` (Gregg suggests processor-specific events) |
| **Memory** | `free`, `vmstat 1` (`free`, `swpd`) | `vmstat 1` `si`/`so` (swapping), `/proc/pressure/memory`, `memory.events` | the OOM killer's messages, which this container can't read from `dmesg` |
| **Disk** | `iostat -x 1` (`%util`), `pidstat -d` | `iostat -x 1` `aqu-sz` and `await`, `/proc/pressure/io` | I/O errors in the kernel log (not visible here) |

The *Errors* column is shorter than it should be because the container can't read the kernel log (`dmesg` is not permitted). On a real machine you'd check there first.

> [!TIP]
> `sar` is part of `sysstat` too, and it can show history, but only if a collector has been recording data, which isn't the case in this container. `sar -u 1 3` (live, three one-second samples) still works; plain `sar -u` reports that it can't open the day's data file.

Now put the checklist to work. Three workers are running in your container, and each behaves differently. Identify them using only monitoring tools, not by reading their code.

::exercise[find-the-hogs]

## What you learned

- The **USE method** asks, for every resource, about utilisation, saturation and errors. Saturation (queuing) is what slows work down, and PSI measures it directly.
- On Linux the **load average** counts runnable tasks *and* tasks in uninterruptible sleep, so it measures demand on the system, not CPU use. Use it for trends, then drill down.
- Every CPU tool derives its percentages from the counters in `/proc/stat`; `iowait` is idle time, guest time is also inside `user`, and `steal` means the hypervisor kept your virtual CPU waiting.
- Know whose numbers you're reading: `/proc` is the VM's, the files in `/sys/fs/cgroup` are your container's.
