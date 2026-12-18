# perf and eBPF

`strace` showed you *which* system calls a program makes. Two questions need more. *Where is the CPU time going*, inside the program's own code and the kernel's? And *can I ask the running kernel a brand-new question* (who opened this file, how long did each disk request take?) without stopping anything?

Linux answers both with the same machinery, and the same limitation applies to your lab: **this container can't use it.** That's the honest situation, so this lesson does two things. It teaches the concepts and the tools you'd use on a normal Linux machine, from reputable sources, without pretending to run them. And it shows, with real programs, exactly where and why the door is closed here.

> [!LIMITATION]
> `perf` and `bpftrace` aren't installed in this course image, and couldn't work if they were. In the sections below, anything you see for them is explanation or a clearly labelled excerpt from the tools' own documentation. Everything shown with a verified transcript was really run in this container.

## Counting, sampling and tracing

Performance tools use three different ways of watching a program:

| Mode | How it works | Answers | Cost |
|---|---|---|---|
| **Counting** | Add up how many times something happens | "How many context switches per second? How many cache misses?" | Almost nothing |
| **Sampling** | Interrupt the program at a fixed rate and note where it is | "Where does the time go?" (a statistical answer) | Low and *constant*: it depends on the sampling rate, not on how busy the program is |
| **Tracing** | Record every single event | "What exactly happened, in what order?" | Grows with the event rate; `strace` stops the program on every system call |

A **sampling profiler** is the standard way to find hot code. At, say, 99 times a second it looks at what each CPU is running and records the instruction address, and usually the whole **call stack** (the chain of functions that led there). After 30 seconds you have about 3,000 stacks per CPU. A function that appears in 40% of them was running about 40% of the time, without anyone having instrumented or slowed the program. (Brendan Gregg's examples use 99 Hz rather than 100 to avoid sampling in lockstep with periodic activity.)

You can feel how this works with no special tool at all. A debugger can stop a process, show where it is, and let it go. If you do that over and over and count which function you find, you've built the crudest possible sampling profiler: the "poor man's profiler". It's slow, since each sample stops the program for a moment, but the statistics are the real thing. `pf-spin` is running in your container. It has four functions, `parse_input`, `hash_blocks`, `sort_records` and `render_page`, and one of them does most of the work. Look at where it is, using `gdb` just to read the program counter:

```bash
pid=$(pgrep -x pf-spin)
gdb -p "$pid" -batch -ex 'info symbol $pc'
```

`-p` attaches to the process, `-batch` runs the commands and exits, and `info symbol $pc` names the function that the program counter points into. The command prints a line such as `render_page + 36 in section .text` (the offset varies). Attaching works because you own the process, the same rule as for `strace -p`. One sample is an anecdote; repeat it and count:

```bash
for i in $(seq 25); do
    gdb -p "$pid" -batch -ex 'info symbol $pc' 2>/dev/null | grep ' in section'
done | awk '{ print $1 }' | sort | uniq -c | sort -rn
```

Which function wins? How many samples do you need before you trust it?

::exercise[hot-function]

`perf` does the same thing properly. The kernel's timer interrupts the CPU at the chosen rate, records the stack in the kernel's own memory and carries straight on, so the overhead is a small fraction of what stopping a process under a debugger costs, and it can sample every process on every CPU at once.

## perf: the Linux profiler

`perf` is a command-line tool that lives in the kernel source tree (`tools/perf`). Its core is **one system call**, `perf_event_open(2)`, which creates a *performance event*: a file descriptor that counts something, or delivers samples, from one of these sources:

| Source | Examples |
|---|---|
| **Hardware** events | The CPU's performance counters: cycles, instructions retired, cache misses, branch misses |
| **Software** events | Counters kept by the kernel: context switches, page faults, CPU migrations, task clock |
| **Tracepoints** | Fixed instrumentation points in the kernel, such as `sched:sched_process_exec` or `syscalls:sys_enter_openat` |
| **kprobes** and **uprobes** | Dynamic probes placed on almost any kernel function (kprobe) or user-space function (uprobe) |

A *counting* event is read back with `read()`; a *sampling* event delivers a sample every N events (or at a given frequency) into a ring buffer shared with the program through `mmap()`. With `PERF_SAMPLE_CALLCHAIN` each sample also carries the call stack. Everything `perf` can do is a combination of those few ideas.

Here are the commands as Brendan Gregg's perf page gives them. **They don't run here**; they're what you'd type on a normal machine:

```bash
perf stat -a sleep 5                   # counting: CPU counters for the whole system, 5 s
perf record -F 99 -a -g -- sleep 30    # sampling: 99 Hz, all CPUs, with call graphs
perf report --stdio                    # read perf.data back as a text report
perf top -F 49                         # live: sample at 49 Hz and show top functions
perf record -e sched:sched_process_exec -a    # tracing: every new process, until Ctrl-C
```

`perf report` coalesces common call paths into a tree with percentages. When the tree is too long to read, a **flame graph** presents the same data as a picture. Gregg's recipe turns `perf` output into one:

```bash
perf record -F 99 -a -g -- sleep 60
perf script | ./stackcollapse-perf.pl > out.perf-folded
./flamegraph.pl out.perf-folded > perf.svg
```

To read a flame graph, remember three things. Each box is a function on the stack, with the function that called it directly below. The **width** of a box is the number of samples in which the function was on the stack, so wide means a lot of CPU time. And the left-to-right order is *alphabetical*, not time: only width and height mean anything. Look for wide boxes near the top, "plateaus", because the top edge shows what was actually on-CPU, and everything below it is how it got there. Graphs are often missing parts when the program was compiled without frame pointers, since stack walking depends on them (`-fno-omit-frame-pointer` fixes that for your own builds).

## What this VM allows

Let's find out how the door is closed. First, `perf` and `bpftrace` simply aren't here:

```console verify=output
$ command -v perf bpftrace || echo neither is installed
neither is installed
```

Ubuntu packages `perf` for each kernel it ships (`linux-tools-6.8.0-...`), and this VM doesn't run an Ubuntu kernel: Docker Desktop's is a `-linuxkit` one, and no package matches it.

```console verify=output
$ apt-cache policy linux-tools-$(uname -r) 2>/dev/null | wc -l
0
```

Next, the kernel's own rule. The `perf_event_paranoid` sysctl decides who may use performance events:

```console verify=output
$ cat /proc/sys/kernel/perf_event_paranoid
2
```

From the kernel's documentation on perf security: `-1` imposes no restrictions; `0` or more excludes raw tracepoints and ftrace function tracing for unprivileged users; `1` or more allows only per-process monitoring, no system-wide monitoring; and **`2` or more** limits monitoring to per-process use, counting user-space code only. The capability **`CAP_PERFMON`** exempts a process from these checks (`CAP_SYS_ADMIN` still works, but is discouraged). So with a paranoid value of 2, an ordinary user may count and sample *its own programs' user-space code*. That alone would be enough to profile your own programs with `perf record` (but not the whole system with `-a`) on a machine where the call is allowed.

Now try it. `perf-open.c`, in your lesson folder, asks for exactly that, a software counter for this process, user space only:

```console verify=output exit=1
$ gcc -o ~/perf-open ~/lessons/perf-and-ebpf/perf-open.c
$ ~/perf-open
perf_event_open failed: Operation not permitted (errno 1)
```

It fails, even though the paranoid level allows what we asked for. `sudo ~/perf-open` fails in the same way. Watching the call shows where the refusal comes from:

```console verify=output
$ strace -e trace=perf_event_open ~/perf-open 2>&1 | grep -o '= -1 EPERM.*'
= -1 EPERM (Operation not permitted)
```

The answer is in `/proc/self/status`:

```console verify=output
$ awk '/^Seccomp:/ { print $2 }' /proc/self/status
2
```

`Seccomp: 2` means a **seccomp filter** is attached to every process in this container. It's a list of system calls that the kernel checks *before* it runs them, and Docker installs a default one. In Docker's default profile `perf_event_open` is allowed only if the container has `CAP_SYS_ADMIN` or `CAP_PERFMON`, and `bpf` only with `CAP_SYS_ADMIN` or `CAP_BPF`. Your container has none of the three (even root's capability set is Docker's default fourteen), so the filter returns `EPERM` and the kernel never gets to apply `perf_event_paranoid`. The two layers work in order:

1. the **seccomp filter** (Docker's default profile) says no to `perf_event_open` and `bpf`;
2. the kernel's own policy (`perf_event_paranoid`, `unprivileged_bpf_disabled`, capabilities) would be consulted next, but the call never reaches it.

Run the same program in a container with the filter switched off (`--security-opt seccomp=unconfined`) and it works at paranoid level 2, which is how you can tell the two layers apart. It's also a warning not to simply do that on a machine you care about.

The tracing tools need more than the call itself. Look at what the VM offers:

```console verify=output
$ ls -A /sys/kernel/tracing | wc -l
0
$ ls -A /sys/kernel/debug | wc -l
0
```

`tracefs` and `debugfs`, where the kernel exposes its tracepoints and kprobes, exist as directories, but nothing is mounted on them and they're empty. On a normal machine `/sys/kernel/tracing/events` lists thousands of tracepoints. The kernel's type information, which modern eBPF tools use to understand kernel structures, *is* there:

```console verify=output
$ test -e /sys/kernel/btf/vmlinux && echo present
present
```

The BTF file `/sys/kernel/btf/vmlinux` exists. But with no way to call `bpf()` and nowhere to attach, it's unused.

Now check which calls a few well-known tracing facilities need, and which this container is allowed to make. `probe.c` in your folder tries six system calls and prints a line for each one. Compile and run it. It also prints a **run id**, a short code that changes every time the lesson is set up.

::exercise[blocked-calls]

## eBPF: programs inside the kernel

**eBPF** (extended Berkeley Packet Filter) is what you reach for when `perf stat` and `perf record` can't answer the question. It lets you load a small *program* into the running kernel, attach it to an event, and have it aggregate data in kernel memory, so that only the answer is copied to user space: a histogram of read sizes, a count of opens per process. You get tracing flexibility close to `strace`, with overhead closer to a counter, because nothing is stopped and nothing is copied until you ask.

The pieces, from the eBPF project's own description:

- **Loading.** A program is handed to the kernel through the `bpf()` system call. It usually needs `CAP_BPF` (or root), unless the kernel allows a limited unprivileged mode.
- **The verifier.** Before a program runs, the kernel *proves it safe*: that it always terminates (bounded loops, size limits), doesn't read uninitialised memory or go out of bounds, and uses only approved helper functions. A program that fails verification is rejected. This is what makes it acceptable to run user-supplied code inside the kernel, unlike a kernel module, which can crash the system.
- **JIT compilation.** The verified bytecode is translated into native instructions so it runs at close to native speed.
- **Hooks.** The program attaches to an event: a system call, a kernel **tracepoint**, a **kprobe** or **uprobe** on any function, a network event, or a perf event such as a sampling timer.
- **Maps.** Shared data structures (hash tables, arrays, ring buffers, stack-trace tables) through which programs keep state and exchange it with user space.
- **Helpers.** A stable set of kernel functions that programs may call, such as reading the current process id or time.

Nobody writes eBPF bytecode by hand. Two toolkits do it for you:

- **bcc**, a toolkit with a Python front end, ships ready-made tools: `opensnoop` (traces `open()` calls), `execsnoop` (new processes), `biolatency` (a histogram of block I/O latency) and `profile` (a CPU sampling profiler using stack traces).
- **bpftrace** is a high-level language, inspired by awk and C and DTrace, that compiles to eBPF. Its tutorial shows one-liners like these (illustration only, **not run here**):

```bash
bpftrace -l 'tracepoint:syscalls:sys_enter_*'
bpftrace -e 'tracepoint:syscalls:sys_enter_openat { printf("%s %s\n", comm, str(args.filename)); }'
bpftrace -e 'tracepoint:raw_syscalls:sys_enter { @[comm] = count(); }'
```

The first lists the tracepoints matching a pattern, the second prints a line for every file opened (the process name and the path), and the third counts system calls per process name in a map `@` and prints it when you press Ctrl-C. The tutorial shows output of this shape for the last one:

```text
Attached 1 probe
^C

@[bpftrace]: 6
@[systemd]: 24
@[snmp-pass]: 96
@[sshd]: 125
```

*(Excerpt of the sample output in the bpftrace one-liners tutorial, github.com/bpftrace/bpftrace, "Syscall Counts By Process": illustrative values from someone else's machine, not this one.)*

## Why containers usually can't

To use either tool inside a container, **every layer** must say yes:

| Layer | What it controls | This lab |
|---|---|---|
| **Seccomp filter** | Whether `perf_event_open` and `bpf` can be called at all | Blocks both (Docker's default profile) |
| **Capabilities** | `CAP_PERFMON` for performance monitoring, `CAP_BPF` for loading eBPF programs (`CAP_SYS_ADMIN` as the old catch-all) | None of them |
| **Kernel policy** | `perf_event_paranoid`, `unprivileged_bpf_disabled` | Paranoid is 2: user-space, own processes only |
| **Mounts** | `tracefs` and `debugfs` for tracepoints and kprobes | Present but empty |
| **Packages** | A `perf` or `bpftrace` that matches the kernel | Not installed, and no matching package |

And there's a deeper reason it's deliberate. A container shares its kernel with the VM and with every other container. `perf` and eBPF can observe *the whole machine*: other containers' processes, system-wide stacks, kernel memory layouts. Allowing them inside an ordinary container would dissolve the isolation, which is why people who need them run a privileged, purpose-built container, or run the tools on the VM's host side. In this course, the lab keeps the door shut, and `strace`, `gdb` sampling and the `/proc` counters are what remain.

## Choosing the tool

| Question | Reach for |
|---|---|
| Is the machine busy, saturated, erroring? | The USE checklist (`vmstat`, `mpstat`, `iostat`, PSI) |
| Which system calls does it make, and which fail? | `strace` (`-c` for counts) |
| Where in the code does the CPU time go? | A sampling profiler: `perf record -g` and a flame graph |
| How often does something happen, cheaply? | `perf stat` or a bpftrace/bcc counter |
| What is the latency distribution of X (block I/O, `read`, a function)? | An eBPF histogram (`biolatency`, bpftrace `hist()`) |

The order matters. Start at the top with the cheap, broad tools; each step down gives more detail and costs more access, more overhead, or both.

## What you learned

- Counting, sampling and tracing trade completeness against overhead. A **sampling profiler** looks at the stack at a fixed rate; the proportion of samples is the proportion of time, and a flame graph's width shows it.
- `perf` is a front end to the `perf_event_open(2)` system call, with hardware, software, tracepoint and probe events. eBPF loads verified, JIT-compiled programs into the kernel, with maps to hold data; `bcc` and `bpftrace` are the usual front ends.
- Here, `perf_event_paranoid` is 2, but Docker's seccomp filter already blocks `perf_event_open` and `bpf` (and `io_uring_setup`) with `EPERM`, `tracefs` and `debugfs` are empty, and no `perf` or `bpftrace` is installed.
- Using these tools in a container needs the seccomp filter relaxed, `CAP_PERFMON` or `CAP_BPF` (or `CAP_SYS_ADMIN`), the right mounts and a matching tool, which is a deliberate trade of isolation for visibility.
