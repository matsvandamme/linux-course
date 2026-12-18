# Limits in action

A limit is only interesting once something hits it. In this lesson you'll hit all three limits of your container on purpose and see what each does to the program that runs into it. They behave very differently: one refuses, one kills, one just slows things down.

This lab runs with `--memory 256m --cpus 0.5 --pids-limit 64`, as in the last lesson. Everything you do here stays inside those limits, and every experiment is **bounded**, so there's no runaway fork bomb.

> [!WARNING]
> Never run an unbounded fork loop (the classic `:(){ :|:& };:`), even in a container. The limits would stop it from taking down the VM, but you'd lose your shell, because your own terminal needs a process slot too. Always give loops a fixed number of rounds.

## The pids limit: fork fails

Read the numbers first:

```console verify=output
$ cat /sys/fs/cgroup/pids.max
64
$ awk '{ print ($1 < 20) ? "a handful of processes" : "many processes" }' /sys/fs/cgroup/pids.current
a handful of processes
```

`pids.current` counts all processes and threads in the cgroup: your shell, `sleep infinity`, `tini`, and whatever else is running. Now try to start far more than 64. The program below is a bounded loop: it forks up to 200 children, each of which just sleeps. When `fork()` fails, it prints the reason, stops, and kills the children it managed to start.

```console verify=output
$ perl -e 'my @k; for (1..200) { my $p = fork(); if (!defined $p) { print "fork failed: $!\n"; last } if (!$p) { sleep 60; exit } push @k, $p } kill "KILL", @k; waitpid($_, 0) for @k'
fork failed: Resource temporarily unavailable
```

That's the error code `EAGAIN` ("try again"), which is what `fork(2)` returns when the cgroup's limit would be exceeded. **Nothing was killed**: the programs that were already running are fine, and the *new* one failed to start. A well-written program handles the error; a shell does it with a retry message. Run this and watch the shell fight for about twenty seconds, then press Enter to get the prompt back:

```bash
for i in $(seq 100); do sleep 20 & done
```

You'll see `bash: fork: retry: Resource temporarily unavailable` lines, because bash tries again before giving up.

The count of refusals is in `pids.events`:

```bash
cat /sys/fs/cgroup/pids.events
```

It has one line, `max N`: the number of times the group's process count hit `pids.max`. This file only says *that* the limit was hit, not who hit it. In a real system, a monitoring tool watches it.

> [!NOTE]
> In a cgroup tree, the events are *hierarchical*: a limit that is hit in a child cgroup is also counted in `pids.events` of its parents. `pids.events.local` counts only the cgroup's own events. You'll see the child side in the last lesson.

::exercise[hit-pids-limit]

## The memory limit: the OOM killer

Memory is different. A program can't be told "no" the way `fork` can, because a program asks for memory and doesn't use it until it touches the pages. So the kernel waits. When the cgroup's use would go over `memory.max`, it first tries to reclaim memory, by dropping cached file data and swapping. If that doesn't help, it runs the **OOM killer** on the cgroup: it picks the process using the most memory and kills it with `SIGKILL`.

Try it. The command below fills a string of one gibibyte, four times your limit. The `sh -c` wrapper prints how the Python program ended:

```console verify=output
$ cd /sys/fs/cgroup
$ before=$(awk '$1 == "oom_kill" { print $2 }' memory.events)
$ sh -c 'python3 -c "x = b\"x\" * (1 << 30)"; echo "exit status $?"'
Killed
exit status 137
$ after=$(awk '$1 == "oom_kill" { print $2 }' memory.events)
$ echo "processes killed by the OOM killer: $(( after - before ))"
processes killed by the OOM killer: 1
```

Exit status 137 is 128 plus 9, the signal number of `SIGKILL`: the usual sign that something was OOM-killed. The shell says `Killed` and the program gets no chance to clean up or to print an error.

> [!NOTE]
> Only the process that grew was killed. Your shell and the other processes in the container kept running, since the killer takes one victim, the biggest, per event. Docker's `--oom-kill-disable` (not used here) switches this off, and the process just hangs instead. Docker's docs warn that it's only safe together with `--memory`.

The counters live in `memory.events`. Read it:

```bash
cat /sys/fs/cgroup/memory.events
```

| Field | Meaning |
|---|---|
| `low` | Reclaimed even though use was below `memory.low`. Zero unless you use `memory.low`. |
| `high` | Throttled for going above `memory.high`. Zero unless you set it. |
| `max` | Usage was about to go over `memory.max`. Each time, the kernel tried to reclaim. This number can be **large**: every bit of memory the program was refused counts. |
| `oom` | The cgroup reached its limit and an allocation was about to fail. |
| `oom_kill` | How many processes the OOM killer killed in this cgroup. |

Compare `max` with `oom_kill` after your experiment. `max` is in the hundreds or thousands, `oom_kill` is 1. A rising `max` with no `oom_kill` is the sign of a container that is *struggling* (reclaiming constantly) without being killed yet.

::exercise[oom-kill]

## The CPU limit: throttling

CPU is the gentlest limit. A process that wants more CPU than its group's quota doesn't fail and doesn't die: it's paused until the next period. Run a loop that wants a full CPU for three seconds, in a group that may use half of one. Compare the numbers in `cpu.stat` before and after:

```console verify=output
$ cd /sys/fs/cgroup
$ read_stat() { awk -v key="$1" '$1 == key { print $2 }' cpu.stat; }
$ used0=$(read_stat usage_usec); thr0=$(read_stat nr_throttled)
$ timeout 3 sh -c 'while :; do :; done' || true
$ used1=$(read_stat usage_usec); thr1=$(read_stat nr_throttled)
$ [ $(( used1 - used0 )) -lt 2000000 ] && echo "used less than 2 s of CPU in 3 s of wall clock"
used less than 2 s of CPU in 3 s of wall clock
$ [ "$thr1" -gt "$thr0" ] && echo "throttled"
throttled
```

(The exact counts differ from run to run, so the transcript only reports the comparison. Print the numbers yourself to see them: about 30 throttled periods for three seconds.) `timeout 3` stops the loop after three seconds, and the `|| true` is there only because `timeout` reports exit status 124 when it has to stop its command.

The picture: with `--cpus 0.5` the period is 100 ms and the quota is 50 ms. A busy loop uses its 50 ms in the first half of a period, and the kernel then holds it back for the other 50 ms. Nearly every one of the 30 periods during the test ended with the group out of quota. In `cpu.stat`:

- `nr_periods` is the number of periods that have passed while the cgroup had runnable processes.
- `nr_throttled` is the number of those periods in which the group used up its quota.
- `throttled_usec` is the total time that its processes spent waiting.
- `usage_usec` is the CPU time actually used, so the loop got about 1.5 s of CPU in 3 s of wall-clock time.

> [!TIP]
> Throttling is why a container can be "slow" without any error in the logs: the process runs fine, then waits, then runs. If a service in a container has jitter in its latency, the first thing to read is `nr_throttled` and `throttled_usec`. Real monitoring tools graph those two.

::exercise[get-throttled]

## Three limits, three behaviours

| Limit | File | What the process sees | Counter |
|---|---|---|---|
| Processes | `pids.max` | `fork()` fails with `EAGAIN`; nothing is killed | `pids.events`: `max` |
| Memory | `memory.max` | The OOM killer sends `SIGKILL` (exit status 137) | `memory.events`: `max`, `oom`, `oom_kill` |
| CPU | `cpu.max` | Nothing fails; the process is paused until the next period | `cpu.stat`: `nr_throttled`, `throttled_usec` |

The softer relatives are `memory.high` (slow the group down instead of killing) and `cpu.weight` (a relative share when CPUs are busy, and no ceiling).

## What you learned

- At `pids.max`, `fork` and `clone` fail with `EAGAIN` and nothing dies. `pids.events` counts the refusals.
- At `memory.max`, the kernel reclaims first and then OOM-kills the biggest process in the cgroup (exit status 137). `memory.events` counts `max`, `oom` and `oom_kill`.
- At `cpu.max`, processes are throttled: paused for the rest of the 100 ms period. `cpu.stat` shows `nr_throttled` and `throttled_usec`, and the CPU time used stays at the quota.
- Always bound your experiments: a loop with a fixed number of rounds, a short `timeout`.
