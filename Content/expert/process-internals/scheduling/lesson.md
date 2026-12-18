# Scheduling and CPU affinity

A computer has a few CPUs and hundreds of processes that want one. The **scheduler** is the part of the kernel that decides, many times per second, which runnable thread gets which CPU next. In the Intermediate level you changed a process's nice value; here you'll look at what that number does underneath, what the other scheduling policies are, how to pin a process to a CPU, and which of these knobs this container refuses to give you, and why.

## Run queues and time slices

Each CPU has its own **run queue**: the list of threads that are ready to run on it. (A thread that is sleeping, waiting for input or a timer, isn't on any run queue.) When the running thread blocks, uses up its **time slice** or is preempted by something more urgent, the scheduler picks the next thread from that CPU's queue. Every scheduling decision happens per CPU, and a load balancer moves threads between CPUs when one queue gets longer than the others.

Linux has several **scheduling classes**, checked in a fixed order. Threads in the real-time and deadline classes always win over everything else; only when none of them wants a CPU does the **fair** class run the ordinary threads. Almost everything on a normal system, your shell, `ps`, a compiler, is in the fair class, under the policy `SCHED_OTHER` (the kernel source calls it `SCHED_NORMAL`).

## From CFS to EEVDF

For the fair class, the original Linux design is the **Completely Fair Scheduler** (CFS), merged in 2007 for Linux 2.6.23. You'll still find it called "the" Linux scheduler in many books, and even in sched(7). Its idea, as the kernel's `sched-design-CFS` document puts it, is to model an "ideal, precise multi-tasking CPU": one that could run every runnable task at the same time, each at `1/nr_running` of full speed. Real hardware can't, so CFS keeps score instead:

- Every task has a **virtual runtime** (`se.vruntime`, in nanoseconds), which grows while the task runs. A task that has had less CPU than the others has a smaller vruntime.
- CFS keeps the runnable tasks sorted by vruntime in a red-black tree and always runs the **leftmost** one, the task that is furthest behind.
- Vruntime isn't plain run time: it's scaled by the task's **weight**. A heavy task's vruntime grows slowly, so it stays near the front and runs more often.

Since Linux 6.6, the fair class has used a different way of choosing: **EEVDF**, the *Earliest Eligible Virtual Deadline First* algorithm (the kernel docs: "Nowadays, CFS is making room for EEVDF"). It keeps CFS's accounting, virtual runtime and weights, and replaces the pick:

- A task's **lag** is the difference between the CPU time it deserved and the time it got. Positive lag means it's owed time.
- Only tasks with lag of zero or more are **eligible**.
- Each task has a **virtual deadline**: roughly when it would finish its next time slice if the CPU were shared perfectly. EEVDF runs the eligible task with the **earliest** deadline.
- A task can ask for a **shorter slice** (the `sched_runtime` field of `sched_setattr(2)`). That moves its deadline closer, so it runs sooner and more often, without receiving any more CPU in total. That's how latency-sensitive tasks get responsiveness.

The kernel here is new enough to be running EEVDF, and your own process shows its slice, in nanoseconds:

```bash
grep -E '^(se.vruntime|se.load.weight|se.slice|policy|prio)' /proc/self/sched
```

`/proc/<pid>/sched` is a debugging view: its fields change between kernel versions, so use it to look, not to build tools. (The older `/proc/sched_debug` and the tunables under `/sys/kernel/debug/sched/` aren't available in this container.)

> [!NOTE]
> sched(7) in the Ubuntu 24.04 manual set still describes CFS as the default. The facts it gives about nice values, policies, priorities and permissions are still right; only the box labelled "how the fair class picks the next thread" has been replaced.

## Nice values are weights

You already know that a higher nice value means a smaller share of the CPU. The share comes from a **weight table** in the kernel. Nice 0 has weight 1024, and each step of nice changes the weight by about 25 per cent (a factor of 1.25, as sched(7) says). The kernel stores each weight scaled by another factor of 1024 (fixed-point arithmetic), and `/proc/self/sched` shows the scaled value:

```console verify=output
$ for n in 0 1 5 10 19; do printf 'nice %2d: ' $n; nice -n $n awk '/^se.load.weight/ { print $3 }' /proc/self/sched; done
nice  0: 1048576
nice  1: 839680
nice  5: 343040
nice 10: 112640
nice 19: 15360
```

Divide by 1024 to get the table's weights: 1024, 820, 335, 110 and 15. When two threads compete for one CPU, each gets its weight divided by the sum: nice 0 against nice 10 is 1024 / (1024 + 110), about **90 per cent** to 10. You can measure this. Two busy loops pinned to the same CPU (the pinning comes in a moment) run for three seconds; `/proc/PID/stat` field 14 is the CPU time a process has used, in clock ticks:

```console verify=output
$ taskset -c 0 nice -n 0 bash -c 'while :; do :; done' & a=$!; taskset -c 0 nice -n 10 bash -c 'while :; do :; done' & b=$!; sleep 3; ta=$(awk '{ print $14 }' /proc/$a/stat); tb=$(awk '{ print $14 }' /proc/$b/stat); kill $a $b; wait 2>/dev/null; awk -v a=$ta -v b=$tb 'BEGIN { s = 100 * a / (a + b); print (s > 85 && s < 95) ? "nice 0 got about 90% of the CPU" : "unexpected share: " s }'
nice 0 got about 90% of the CPU
```

Two things have to be true for this to work. The two loops must really compete (hence `taskset -c 0`), and nice differences only matter *between threads that share a run queue and a scheduling group*. Linux also has **autogroup**: every session (every terminal window) forms a group, and CPU is first divided between groups and then within them. On a desktop system with autogroup active, a `nice` in one terminal then can't take CPU from a busy job in another; `/proc/PID/autogroup` shows a process's group and the group's own nice value. Don't count on that here: in this container, two busy loops started in separate sessions (`setsid`) still split 90/10 by their own nice values, so autogroup isn't changing the outcome.

## Scheduling policies

The policy decides which class a thread is in and how it's treated. `chrt` ("change real-time attributes") shows and sets it:

| Policy | Class | Notes |
|---|---|---|
| `SCHED_OTHER` | fair | The default. Uses nice. |
| `SCHED_BATCH` | fair | For CPU-bound, non-interactive work: the scheduler assumes the thread is a hog and preempts others on wake-ups a little less eagerly. |
| `SCHED_IDLE` | fair | Weaker even than nice 19: weight 3 (kernel's `WEIGHT_IDLEPRIO`) against 15. Nice is ignored. |
| `SCHED_FIFO` | real-time | Priority 1 to 99. Runs until it blocks or yields, or something of higher priority appears. No time slices. |
| `SCHED_RR` | real-time | Like FIFO, but threads of equal priority take turns in time slices. |
| `SCHED_DEADLINE` | deadline | Declares "runtime *R* every period *P*, finishing within deadline *D*"; the kernel guarantees it or refuses it. Beats everything else. |

A real-time thread that never blocks can hold a CPU forever, which is why these policies are privileged. `chrt -m` prints each policy's priority range:

```console verify=output
$ chrt -m
SCHED_OTHER min/max priority	: 0/0
SCHED_FIFO min/max priority	: 1/99
SCHED_RR min/max priority	: 1/99
SCHED_BATCH min/max priority	: 0/0
SCHED_IDLE min/max priority	: 0/0
SCHED_DEADLINE min/max priority	: 0/0
```

The `-b`, `-i`, `-f`, `-r`, `-d` and `-o` options of `chrt` pick the policy; the number that follows is the priority (always 0 for the fair and deadline policies), and then the command to run. With `-p` it changes a running process, and `chrt -p PID` alone just reads it.

### What an ordinary user may set

The rules are in sched(7), under *Privileges and resource limits*:

- Anyone may move their own threads to `SCHED_BATCH` or `SCHED_IDLE`, and between those and `SCHED_OTHER` with the one exception below.
- Real-time priorities need the capability `CAP_SYS_NICE`, or a non-zero `RLIMIT_RTPRIO` resource limit (the soft limit caps the priority an unprivileged thread may set).
- `SCHED_DEADLINE` needs `CAP_SYS_NICE`.
- Lowering a nice value below the current one needs `CAP_SYS_NICE` or room under `RLIMIT_NICE`.
- Once in `SCHED_IDLE`, a thread can return to `SCHED_BATCH` or `SCHED_OTHER` **only if** its nice value falls within the range `RLIMIT_NICE` permits.

In this container there's neither the capability nor any room in the two resource limits (`ulimit -r` shows `RLIMIT_RTPRIO`, `ulimit -e` shows `RLIMIT_NICE`), so try it:

```console verify=output
$ ulimit -r; ulimit -e
0
0
$ chrt -b 0 bash -c 'chrt -p $$' | sed 's/^pid [0-9]*/pid N/'
pid N's current scheduling policy: SCHED_BATCH
pid N's current scheduling priority: 0
```

The default policy of an unprivileged user can move *down* to batch. A real-time policy is another matter:

```console verify=output exit=1
$ chrt -f 10 true
chrt: failed to set pid 0's policy: Operation not permitted
```

`pid 0` in that message means "the calling thread": `chrt` set the policy and then ran the command. And `sudo` doesn't help, because root in a Docker container has lost `CAP_SYS_NICE` from its bounding set, the upper limit of what any process here can ever hold:

```console verify=output exit=1
$ sudo chrt -r 10 true
chrt: failed to set pid 0's policy: Operation not permitted
```

```console verify=output exit=1
$ sudo capsh --has-b=cap_sys_nice
cap[cap_sys_nice] not in bounding vector
```

`SCHED_DEADLINE` fails the same way (`chrt -d` with the three `--sched-…` options). On your own Linux machine, `sudo chrt -f 10 command` works.

Now the one-way door. `SCHED_BATCH` goes back to `SCHED_OTHER` without trouble, but `SCHED_IDLE` doesn't. The kernel only allows the way back if the thread's nice value is within what `RLIMIT_NICE` permits, and with that limit at 0 (the `ulimit -e` value above) no nice value qualifies.

```console verify=output
$ chrt -b 0 bash -c 'chrt -o -p 0 $$ && chrt -p $$' | sed 's/^pid [0-9]*/pid N/'
pid N's current scheduling policy: SCHED_OTHER
pid N's current scheduling priority: 0
$ chrt -i 0 bash -c 'chrt -o -p 0 $$' 2>&1 | sed 's/pid [0-9]*/pid N/'
chrt: failed to set pid N's policy: Operation not permitted
```

> [!WARNING]
> Putting a running process under `SCHED_IDLE` here can't be undone without restarting it. That's by design (a process that gave up CPU time can't just take it back), and it's why the exercise below tells you which of the two policies to use.

### SCHED_IDLE next to SCHED_BATCH

Both give CPU time away; they differ in how much. `SCHED_IDLE` has a tiny weight, so it only gets leftovers. Its weight shows in `/proc/self/sched`:

```console verify=output
$ chrt -i 0 awk '/^se.load.weight/ { print $3 }' /proc/self/sched
3072
```

3072 is 3 × 1024, against nice 19's 15360. `SCHED_BATCH` keeps the nice-based weight and only softens wake-up preemption. Use batch for jobs you want to finish but not get in the way; use idle for things like indexers that should never slow anything else down.

::exercise[background-policies]

## CPU affinity

Every thread also has an **affinity mask**: the set of CPUs it may run on. By default it's all of them. Pinning a thread to one CPU keeps its cache warm, keeps a noisy job away from the CPUs you reserved for something else, and makes measurements repeatable. The mask is in `/proc/PID/status` as `Cpus_allowed_list`, and `taskset` reads and changes it:

| Command | Meaning |
|---|---|
| `taskset -cp PID` | Print the CPU list of a running process |
| `taskset -cp 0,2 PID` | Change it. The list may contain ranges: `0-3` |
| `taskset -c 0 command` | Start a command already pinned to CPU 0 |

The mask is inherited by children (so a pinned shell pins everything it starts), and `nproc` honours it:

```console verify=output
$ taskset -c 0 nproc
1
$ taskset -c 0 bash -c 'grep Cpus_allowed_list /proc/self/status'
Cpus_allowed_list:	0
```

The CPUs you may use are further limited by the container's **cpuset** (`cpuset.cpus.effective` in the cgroup directory), and the *amount* of CPU time is limited by a different mechanism, `cpu.max`, which throttles the whole container however many CPUs it can see. `nproc --all`, `lscpu` and `/proc/cpuinfo` show the VM's CPUs, not your quota. Affinity picks *where* a thread may run; a quota limits *how much* it can run.

You may change the affinity of your own processes. To change another user's process you need `CAP_SYS_NICE`: root without that capability fails:

```bash
sleep 300 &
sudo taskset -cp 0 $!        # taskset: failed to set pid ...'s affinity: Operation not permitted
```

::exercise[pin-to-cpu-zero]

## What you learned

- Each CPU has a run queue; the scheduler picks the next thread from it. The fair class has used EEVDF since Linux 6.6, which keeps CFS's virtual runtime and weights but picks the eligible task with the earliest virtual deadline.
- Nice values map to weights, about 25 per cent per step: nice 0 against nice 10 is roughly a 90/10 split of a shared CPU. `/proc/PID/sched` shows the weight and slice.
- `SCHED_OTHER`, `SCHED_BATCH` and `SCHED_IDLE` are fair-class policies that anyone may choose; `SCHED_FIFO`, `SCHED_RR` and `SCHED_DEADLINE` are privileged, and need `CAP_SYS_NICE` (or `RLIMIT_RTPRIO` for FIFO and RR). Leaving `SCHED_IDLE` is also restricted.
- `taskset` and `Cpus_allowed_list` handle CPU affinity; changing another user's affinity needs `CAP_SYS_NICE`, which this container lacks even for root.
