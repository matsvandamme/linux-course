# Creating cgroups

Docker sets a container's limits once, when it starts the container. But cgroups are just directories, and with the right privilege you can create your own: put a process in a box, give the box a ceiling, and watch the kernel hold the process to it. That's what systemd does for every service, and what a container runtime does for every container. In this lesson you'll do it by hand.

This lab has `CAP_SYS_ADMIN` again (as in the namespaces lesson), together with the same limits as before: `--memory 256m --cpus 0.5 --pids-limit 64`. The cgroups you create live *inside* the container's own cgroup, so they can only share what the container already has.

## Step 1: make the tree writable

You saw that `/sys/fs/cgroup` is mounted read-only. Creating a cgroup fails, even as root:

```console verify=output exit=1
$ mkdir /sys/fs/cgroup/nc-demo
mkdir: cannot create directory ‘/sys/fs/cgroup/nc-demo’: Read-only file system
```

Docker mounts it read-only on purpose: a container that could write there could lift its own limits (though only inside its own sub-tree). With `CAP_SYS_ADMIN` you can remount it read-write:

```console verify=output
$ sudo mount -o remount,rw /sys/fs/cgroup
$ findmnt -no OPTIONS /sys/fs/cgroup | cut -d, -f1
rw
```

## Step 2: create a child cgroup

A cgroup is created with `mkdir`. The kernel fills the new directory with its control files:

```console verify=output
$ sudo mkdir /sys/fs/cgroup/nc-demo
$ ls /sys/fs/cgroup/nc-demo | grep -E '^(cpu|memory|pids)\.max$' | wc -l
0
$ wc -c < /sys/fs/cgroup/nc-demo/cgroup.controllers
0
```

The new group has no `cpu.max`, `memory.max` or `pids.max`, and `cgroup.controllers` (the controllers available to it) is empty. A child gets the controllers its **parent has enabled in `cgroup.subtree_control`**, and that file is empty in the container's cgroup. (Remember `wc -c < /sys/fs/cgroup/cgroup.subtree_control` printed 0 in the first lesson.)

## Step 3: enable controllers (and the "no internal processes" rule)

Resource control in cgroup v2 is a top-down matter: a parent decides which controllers its children may use, by writing `+name` into `cgroup.subtree_control`. Try to enable the memory controller for the children:

```console verify=output exit=1
$ echo +memory | sudo tee /sys/fs/cgroup/cgroup.subtree_control > /dev/null
tee: /sys/fs/cgroup/cgroup.subtree_control: Device or resource busy
```

`Device or resource busy` (`EBUSY`) is the kernel enforcing the **no internal processes** rule: a cgroup that has processes of its own can't also hand out resources to child cgroups. Otherwise a child cgroup would compete for memory against the loose processes of its parent, and the controller would have no sensible way to divide it. The cgroup-v2 documentation puts it as: only domain cgroups which don't contain any processes can have domain controllers enabled in their `cgroup.subtree_control`. Processes must live in the **leaves** of the tree.

Your container's cgroup has processes: `tini`, `sleep infinity` and your shell. The fix is what every program that manages cgroups inside a container does: create a leaf, move all the existing processes into it, and only then enable the controllers.

```console verify=output
$ cd /sys/fs/cgroup
$ sudo mkdir nc-init
$ sudo sh -c 'for p in $(cat /sys/fs/cgroup/cgroup.procs); do echo $p > /sys/fs/cgroup/nc-init/cgroup.procs 2>/dev/null || true; done'
$ wc -l < cgroup.procs
0
$ echo "+cpu +memory +pids" | sudo tee cgroup.subtree_control > /dev/null
$ cat cgroup.subtree_control
cpu memory pids
$ cat /proc/self/cgroup
0::/nc-init
$ ls /sys/fs/cgroup/nc-demo | grep -E '^(cpu|memory|pids)\.max$'
cpu.max
memory.max
pids.max
```

Here is what happened, step by step:

1. `nc-init` is the leaf. (The `nc-` prefix marks the cgroups of this course.)
2. A cgroup's `cgroup.procs` lists its processes' PIDs. **Writing one PID** into another cgroup's `cgroup.procs` moves that process (all its threads) there. The loop moves every PID of the root, including the shell running it and your own shell. A few PIDs vanish while the loop runs (the `cat` itself, for one), which is why the errors are silenced.
3. The root cgroup is now empty, so the kernel accepts the `+cpu +memory +pids` line. Only the controllers listed in `cgroup.controllers` can be enabled.
4. Existing children, like `nc-demo`, immediately gain the controllers' files.

From now on, new processes of the container, including every new `docker exec` shell, are placed in `nc-init`, because a child is born in its parent's cgroup. The container itself keeps running.

> [!WARNING]
> Don't try `+cpu` or `+pids` *first* while processes are still in the container's cgroup. Those two controllers are "threaded", so the kernel accepts them, and it quietly turns the cgroup into a "domain threaded" one (`cgroup.type` shows it). After that, `memory` can no longer be enabled (`Operation not supported`), and children show `domain invalid`. If it happens, use **Reset Lesson**, which recreates the lab. Always move the processes first.

## Step 4: move a process and limit its CPU

Give `nc-demo` a CPU quota of 20 000 µs per 100 000 µs period, which is 20 % of one CPU:

```console verify=output
$ echo "20000 100000" | sudo tee /sys/fs/cgroup/nc-demo/cpu.max
20000 100000
```

You can move your own shell into the group (the `$$` is your shell's PID, which your shell expands before `sudo` runs), look, and move it back:

```console verify=output
$ echo $$ | sudo tee /sys/fs/cgroup/nc-demo/cgroup.procs > /dev/null
$ cat /proc/self/cgroup
0::/nc-demo
$ echo $$ | sudo tee /sys/fs/cgroup/nc-init/cgroup.procs > /dev/null
$ cat /proc/self/cgroup
0::/nc-init
```

Now start a busy loop that belongs to the group from its first instruction. A root shell writes its own PID (`$$`) into `cgroup.procs`, and then replaces itself (`exec`) with the loop, so the loop keeps that PID and that cgroup. The parentheses and `setsid` detach it from your terminal:

```console verify=output
$ (setsid sudo sh -c 'echo $$ > /sys/fs/cgroup/nc-demo/cgroup.procs; exec sh -c "while :; do :; done"' </dev/null >/dev/null 2>&1 &)
$ sleep 1
$ wc -l < /sys/fs/cgroup/nc-demo/cgroup.procs
1
```

(In an exercise you can use a plain `&` instead of the parentheses.) The loop wants a whole CPU. Measure how much it gets over three seconds, using the group's own `cpu.stat`:

```console verify=output
$ cd /sys/fs/cgroup/nc-demo
$ used0=$(awk '$1 == "usage_usec" { print $2 }' cpu.stat); sleep 3; used1=$(awk '$1 == "usage_usec" { print $2 }' cpu.stat)
$ [ $(( (used1 - used0) / 30000 )) -le 25 ] && echo "at most about 20 percent of one CPU"
at most about 20 percent of one CPU
$ [ "$(awk '$1 == "nr_throttled" { print $2 }' cpu.stat)" -gt 0 ] && echo "throttled"
throttled
```

The arithmetic: 3 seconds is 3 000 000 µs, and 1 % of that is 30 000 µs, so dividing the CPU time used by 30 000 gives the percentage. It comes out near 20: the process wanted 100 % and the kernel held it to the quota. (The `-le 25` leaves room for rounding, because the real figure is 19 or 20.) The container's own limit of 0.5 CPU is still the ceiling for all the groups together. Your 20 % is a share of that.

`cpu.weight` works too (it's the relative alternative, with no ceiling), and so do the other controllers. Memory limits are written in bytes, or with a suffix:

```console verify=output
$ echo 64M | sudo tee /sys/fs/cgroup/nc-demo/memory.max
64M
$ cat /sys/fs/cgroup/nc-demo/memory.max
67108864
```

::exercise[cpu-quota]

## Removing a cgroup

A cgroup is removed with `rmdir`, not `rm`, and only when it's empty: no processes and no child cgroups. The busy loop is still in `nc-demo`:

```console verify=output exit=1
$ sudo rmdir /sys/fs/cgroup/nc-demo
rmdir: failed to remove '/sys/fs/cgroup/nc-demo': Device or resource busy
```

You could kill the processes one by one, but there's a better way: writing `1` to `cgroup.kill` sends `SIGKILL` to every process in the cgroup and its descendants, even ones that are forking at that moment. The file `cgroup.events` has a `populated` line that goes to `0` when the cgroup and its children are empty. Wait for it, then remove the group:

```console verify=output
$ echo 1 | sudo tee /sys/fs/cgroup/nc-demo/cgroup.kill > /dev/null
$ until [ "$(awk '$1 == "populated" { print $2 }' /sys/fs/cgroup/nc-demo/cgroup.events)" = 0 ]; do sleep 0.1; done
$ sudo rmdir /sys/fs/cgroup/nc-demo
$ ls -d /sys/fs/cgroup/nc-*
/sys/fs/cgroup/nc-init
```

## A process cap, and the child's events

The same recipe works for the other controllers. This time, create a group that may hold five processes, and run a process in it that tries to start many more. A small shell function, `incg`, runs any command inside a named cgroup (the same trick as the busy loop: a root shell moves itself, then `exec`s the command). The perl loop is bounded: at most 40 children, which sleep, and are killed at the end:

```console verify=output
$ incg() { sudo sh -c 'echo $$ > "/sys/fs/cgroup/$0/cgroup.procs"; exec "$@"' "$@"; }
$ sudo mkdir /sys/fs/cgroup/nc-small
$ echo 5 | sudo tee /sys/fs/cgroup/nc-small/pids.max
5
$ incg nc-small perl -e 'my @k; for (1..40) { my $p = fork(); if (!defined $p) { print "fork failed: $!\n"; last } if (!$p) { sleep 20; exit } push @k, $p } kill "KILL", @k; waitpid($_, 0) for @k'
fork failed: Resource temporarily unavailable
$ [ "$(awk '$1 == "max" { print $2 }' /sys/fs/cgroup/nc-small/pids.events)" -gt 0 ] && echo "refused forks are counted in nc-small"
refused forks are counted in nc-small
$ until sudo rmdir /sys/fs/cgroup/nc-small 2>/dev/null; do sleep 0.1; done
```

The `sh` that moved itself into the group became the `perl` process, and its children were born inside `nc-small`, so they were held to five processes. The refusals show up in the **child's own** `pids.events`, and they show up in the container's `pids.events` too (events are hierarchical, as you read before). Your shell outside the group wasn't affected at all.

::exercise[pids-cap]

## Putting it together: what runtimes do

What you just did by hand is what a container runtime does for each container:

1. create a cgroup directory for the container;
2. write the limits (`memory.max`, `cpu.max`, `pids.max`) into its files, which Docker does from `--memory`, `--cpus` and `--pids-limit`;
3. start the container's first process in that cgroup (or move it there), so that all its descendants inherit the cgroup;
4. on exit, kill what's left with `cgroup.kill` and `rmdir` the directory.

And the cgroup *namespace* from the first lessons is why the container sees its own cgroup as the root `/`: it can build a tree below it without seeing anything above.

> [!NOTE]
> **Reset Lesson** recreates this lab container, which removes everything you created here. The lesson's reset script also removes the `nc-*` cgroups by hand (killing what runs in them, moving the container's processes out of `nc-init`, switching the controllers off, and making `/sys/fs/cgroup` read-only again), so it works on a container that isn't recreated, too.

## What you learned

- `/sys/fs/cgroup` is read-only in a normal container. With `CAP_SYS_ADMIN`, `mount -o remount,rw /sys/fs/cgroup` makes it writable, and `mkdir` creates a child cgroup.
- A child only has the controllers the parent enabled in `cgroup.subtree_control`. Enabling needs a parent with no processes of its own (the *no internal processes* rule), so first move the container's processes into a leaf such as `nc-init`; otherwise you get `EBUSY`.
- Writing a PID to `cgroup.procs` moves that process, and children are born into their parent's cgroup. `cpu.max` (`quota period`), `memory.max` and `pids.max` then limit the group, and `cpu.stat`, `memory.events` and `pids.events` show the effect.
- A cgroup is removed with `rmdir` once it's empty. `cgroup.kill` and the `populated` line in `cgroup.events` empty it reliably.
