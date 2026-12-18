# A container by hand

You have a root filesystem, and you know what the kernel can wrap around a process. This lesson puts them together. With three commands (`unshare`, `chroot` and a few writes into `/sys/fs/cgroup`) you'll start a process that has its own hostname, its own process list, its own mount table and its own limits. That is a container, and there will be no Docker in it.

## The lab

Creating namespaces and mounting `/proc` need `CAP_SYS_ADMIN`, which this lesson's lab adds (as in *Creating namespaces* and *Creating cgroups*; the limits are the same: 256 MB, half a CPU, 64 processes for the whole lab). So most commands start with `sudo`: the capability belongs to root.

Setup has prepared the root filesystem from the last lesson in `~/lessons/by-hand/rootfs`: BusyBox with its applet links, `/etc/passwd`, the empty mount points, and three device files in `/dev` (`null`, `zero`, `urandom`).

```console verify=output
$ ls ~/lessons/by-hand/rootfs
bin
dev
etc
proc
root
sys
tmp
$ ls ~/lessons/by-hand/rootfs/dev
null
urandom
zero
```

## Step 1: namespaces around a chroot

One command does the whole job. Here it is, with the root filesystem in the shell variable `R`:

```bash
R=~/lessons/by-hand/rootfs
sudo unshare --pid --fork --mount --uts --ipc --net --mount-proc=$R/proc chroot $R /bin/sh
```

`unshare` creates the namespaces, then runs the rest of the line inside them. In order:

1. `--pid --fork`: a new PID namespace. `--fork` is needed because a process can't move *itself* into one: the forked child becomes PID 1 (see *Creating namespaces*).
2. `--mount`: a new mount namespace, a private copy of the mount table. `unshare` makes it *private* (`--propagation private` is the default), so nothing mounted in it leaks back out. That also matters for `pivot_root`, as you'll see.
3. `--uts`, `--ipc`, `--net`: private hostname, System V IPC and network stack.
4. `--mount-proc=DIR`: mounts a fresh `proc` filesystem on `DIR` **inside the new mount namespace**, before the program starts. Because the mounting process is in the new PID namespace, the `proc` it mounts shows only that namespace's processes. This option implies `--mount`.
5. `chroot $R /bin/sh`: the program that `unshare` runs. It switches the root directory to the rootfs and executes the shell, which becomes PID 1 of the container.

Let it run a few commands for you instead of a shell. These show the isolation, in order: the hostname, the PID, the process, the mounts and the network.

```console verify=output
$ R=$HOME/lessons/by-hand/rootfs
$ sudo unshare --pid --fork --mount --uts --ipc --net --mount-proc=$R/proc chroot $R /bin/sh -c 'hostname ct-demo; hostname; echo "I am PID $$"; cat /proc/1/comm; cat /proc/mounts; ip link show eth0 >/dev/null 2>&1 || echo "no eth0 here"'
ct-demo
I am PID 1
sh
proc /proc proc rw,nosuid,nodev,noexec,relatime 0 0
no eth0 here
$ hostname
linuxcourse
```

Look at what each line proves:

- **`ct-demo`**: the UTS namespace is private. Your container is still called `linuxcourse`.
- **`PID 1`** and **`sh`**: the shell is the first and only process the container knows. The `tini` of your own container isn't visible, because `/proc` is the new namespace's. Without `--mount-proc`, `/proc` would be the empty directory of the rootfs.
- **the mount table**: one line. The container sees only what is mounted below its root. Your container's overlay root, `/dev`, `/sys` and the rest still exist in the old mount table, but they're out of reach of the new root.
- **`no eth0 here`**: the network namespace starts without `eth0`. (It isn't entirely empty: the kernel adds a loopback and a few tunnel devices such as `tunl0`, all down.) Connecting it to the outside world is the topic of *Network namespaces* and *Bridges*.

> [!TIP]
> Forget the device files and nothing complains: `echo x > /dev/null` quietly creates an ordinary file called `null` in the rootfs's `/dev`, and "discarded" output piles up in it. Setup made `null`, `zero` and `urandom` with `mknod -m 666 NAME c MAJOR MINOR`, as in the last lesson.

## chroot is not a wall

`chroot` only changes where `/` points for the process. It isn't a security boundary: the `chroot(2)` man page says it isn't intended to be used for any kind of confinement, and a root process that still has `CAP_SYS_CHROOT` can step out of it. Real runtimes use `pivot_root(2)` instead. It swaps the *root mount* of the mount namespace with a new one, and then the old root can be unmounted, so that no path leads back. The recipe, from the `pivot_root(2)` man page, is: make the new root a mount point by bind-mounting it onto itself, then `pivot_root NEW OLD` (with `OLD` underneath `NEW`), then `umount -l OLD`. The kernel also requires the mounts around it to be private, which is one more reason `unshare` makes the new namespace private.

> [!LIMITATION]
> `pivot_root` doesn't work in this lab, even with `CAP_SYS_ADMIN`. Docker's default seccomp profile blocks the system call outright ("Deny pivot_root, should be privileged operation", as the Docker documentation lists it), so the kernel never even looks at the arguments:

```console verify=output exit=1
$ sudo pivot_root /nonexistent /nonexistent 2>&1
pivot_root: failed to change root from `/nonexistent' to `/nonexistent': Operation not permitted
```

The paths here don't exist, and the error is still `Operation not permitted`, not `No such file or directory`. A system call that gets past seccomp would complain about the paths. So this lesson uses `chroot` inside a private mount namespace, which works, and keeps the old mounts out of sight, although unlike `pivot_root` it doesn't remove them.

## Step 2: leave it running and look from outside

A container is a running process, so start one that stays: it sets its hostname and then replaces itself (`exec`) with a long `sleep`. `setsid` and the redirections keep it alive after your command returns, and the parentheses stop your shell from tracking it as a job:

```console verify=output
$ R=$HOME/lessons/by-hand/rootfs
$ (setsid sudo unshare --pid --fork --mount --uts --ipc --net --mount-proc=$R/proc chroot $R /bin/sh -c 'hostname ct-demo; exec sleep 8801' </dev/null >/dev/null 2>&1 &)
$ until pgrep -x -f 'sleep 8801' >/dev/null; do sleep 0.2; done
$ pid=$(pgrep -x -f 'sleep 8801')
$ sudo readlink /proc/$pid/root
/home/learner/lessons/by-hand/rootfs
$ sudo awk '/^NSpid/ { print NF - 1, $NF }' /proc/$pid/status
2 1
```

From the container's own PID namespace (yours), the `sleep` is an ordinary process with an ordinary PID. Its root directory is the rootfs, and `NSpid` shows what the previous lesson promised: it has two PIDs, one in each PID namespace it's visible in, and the innermost is 1.

Compare the namespaces of the container's process with those of PID 1 of your own container, as in *Namespaces you're already in*:

```console verify=output
$ pid=$(pgrep -x -f 'sleep 8801')
$ for ns in cgroup ipc mnt net pid time user uts; do [ "$(sudo readlink /proc/$pid/ns/$ns)" = "$(sudo readlink /proc/1/ns/$ns)" ] && echo "$ns: shared" || echo "$ns: private"; done
cgroup: shared
ipc: private
mnt: private
net: private
pid: private
time: shared
user: shared
uts: private
$ sudo nsenter --target "$pid" --uts hostname
ct-demo
$ hostname
linuxcourse
```

Five private namespaces, and three shared because you didn't ask for them. A runtime like Docker adds `--cgroup` and `--time`; you'll use `--cgroup` in a moment. The user namespace is shared, so `root` in the container is the very same root as outside, and that is why a container escape is serious. Rootless containers add a user namespace; the last lesson covers that.

You can also *join* the container, which is what `docker exec` does. `nsenter` enters the mount and PID namespaces of the target (`--mount --pid`) and switches the root directory to the target's root (`--root`, then `--wd=/`):

```console verify=output
$ pid=$(pgrep -x -f 'sleep 8801')
$ sudo nsenter --target "$pid" --mount --pid --root --wd=/ /bin/cat /proc/1/comm
sleep
```

The PID 1 of this container is `sleep`. Now stop it. Sending `SIGTERM` does nothing, and that is on purpose: the kernel protects the init process of a PID namespace from signals it hasn't asked for, even from processes in the parent namespace. `SIGKILL` always works, and when PID 1 dies, everything else in the namespace goes with it:

```console verify=output
$ pid=$(pgrep -x -f 'sleep 8801')
$ sudo kill "$pid"; sleep 0.5; [ -d /proc/$pid ] && echo "still running"
still running
$ sudo kill -KILL "$pid"; sleep 0.5; [ -d /proc/$pid ] || echo "gone"
gone
```

::exercise[container-up]

## Step 3: put it in a cgroup

Namespaces only change what the process sees. To limit what it uses, put it in a cgroup, as in *Creating cgroups*. The recipe, briefly:

1. Make `/sys/fs/cgroup` writable.
2. Move the lab's processes into a leaf, `ct-init`, because a cgroup with processes of its own can't hand controllers to its children.
3. Enable the controllers for the children, then create the container's cgroup and write its limits.

```console verify=output
$ sudo mount -o remount,rw /sys/fs/cgroup
$ sudo mkdir -p /sys/fs/cgroup/ct-init
$ sudo sh -c 'for p in $(cat /sys/fs/cgroup/cgroup.procs); do echo $p > /sys/fs/cgroup/ct-init/cgroup.procs 2>/dev/null || true; done'
$ echo "+cpu +memory +pids" | sudo tee /sys/fs/cgroup/cgroup.subtree_control > /dev/null
$ sudo mkdir /sys/fs/cgroup/ct-box
$ echo 48M | sudo tee /sys/fs/cgroup/ct-box/memory.max
48M
$ echo 6 | sudo tee /sys/fs/cgroup/ct-box/pids.max
6
```

(If you did *Creating cgroups* in this same lab without resetting, `nc-init` is already there and the controllers are already enabled. The commands still work.) Now the point: the container's process has to be **in the cgroup before it starts the container**, so that every process of the container is born inside it. `unshare` itself can't do that, so a small root shell moves *itself* into the cgroup (by writing its PID, `$$`, into `cgroup.procs`) and then replaces itself with `unshare`:

```console verify=output
$ R=$HOME/lessons/by-hand/rootfs
$ sudo sh -c 'echo $$ > /sys/fs/cgroup/ct-box/cgroup.procs; exec unshare --pid --fork --mount --uts --ipc --net --cgroup --mount-proc=$0/proc chroot $0 /bin/sh -c "cat /proc/self/cgroup; for i in 1 2 3 4 5 6 7 8; do sleep 20 & done"' $R 2>/dev/null || true
0::/
$ [ "$(awk '$1 == "max" { print $2 }' /sys/fs/cgroup/ct-box/pids.events)" -gt 0 ] && echo "the cgroup refused forks"
the cgroup refused forks
```

What happened:

- `--cgroup` creates a cgroup namespace *after* the shell moved into `ct-box`, so `ct-box` is the container's cgroup root. The container prints `0::/`, as your own container does: it can't tell it's inside `ct-box`.
- The container tried to start eight `sleep` processes, and the pids limit of 6 (which counts the `unshare`, shell and `sleep` processes) stopped the loop. The shell reported `can't fork` on its standard error, which the command threw away, and exited with status 2, which ended the container (`|| true` keeps that status out of your way). The refusals are counted in `pids.events`.
- The memory limit is enforced in the same way, with the OOM killer instead of refused forks, as you saw in *Limits in action*.

Inspect a running container's cgroup the same way you found its namespaces: the file `/proc/<pid>/cgroup`, from outside, names it. Clean up the cgroup (`cgroup.kill` kills everything in it, and `rmdir` needs it empty):

```console verify=output
$ echo 1 | sudo tee /sys/fs/cgroup/ct-box/cgroup.kill > /dev/null
$ until [ "$(awk '$1 == "populated" { print $2 }' /sys/fs/cgroup/ct-box/cgroup.events)" = 0 ]; do sleep 0.1; done
$ sudo rmdir /sys/fs/cgroup/ct-box
$ ls -d /sys/fs/cgroup/ct-*
/sys/fs/cgroup/ct-init
```

::exercise[limit-it]

## What a runtime adds

You've now done by hand what `runc` does for every container. What a real runtime adds on top:

- **Mounts**: a `tmpfs` for `/dev` with the standard device nodes, `/sys` and `/proc` (read-only in parts), `/dev/pts`, `/dev/shm`, and your volumes.
- **`pivot_root`** instead of `chroot`, and unmounting the old root.
- **Capabilities and seccomp**: dropping the bounding set to the configured list and loading the filter, just before `exec`.
- **A user namespace**, if the container is rootless.
- **Bookkeeping**: a state directory, hooks, the console, the exit code and cleanup.

The last two lessons show what an image is made of and how that list is written down for runtimes, in the OCI specifications.

## What you learned

- A container is `unshare` + `chroot` + `/proc`: `unshare --pid --fork --mount --uts --ipc --net --mount-proc=ROOT/proc chroot ROOT /bin/sh`. `--fork` makes the child PID 1, `--mount-proc` mounts the new PID namespace's `/proc` in the private mount namespace.
- From outside, a container is a process: `/proc/<pid>/root` is its rootfs, `/proc/<pid>/ns/*` compared with PID 1's shows which namespaces are private, and `NSpid` lists its PIDs. `nsenter` joins it, like `docker exec`.
- PID 1 of a PID namespace ignores `SIGTERM` from outside. `SIGKILL` kills it and with it the whole namespace.
- A cgroup is created by `mkdir`, limited by writing files, and joined by writing a PID. Move the process in *before* it starts the container, then add `--cgroup`.
- `pivot_root` is what real runtimes use, but Docker's seccomp profile blocks it here. `chroot` alone is not a security boundary.
