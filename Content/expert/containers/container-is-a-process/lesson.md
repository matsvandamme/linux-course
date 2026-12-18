# A container is a process

A container looks like a tiny computer: it has its own hostname, its own process list, its own files. It isn't one. There is no second kernel, no virtual hardware and no boot. A container is **an ordinary Linux process** to which the kernel has applied a handful of features: namespaces, a cgroup, a capability set, a seccomp filter and a different root directory. In this module you'll build one by hand. First you'll take your own container apart and find each ingredient where it sits.

You've met some of the ingredients already, in *Namespaces and cgroups*, and the security ones have their own lessons in *Security internals*. Here we put them side by side, because the point is that a container is *nothing more than these*.

## The main process

Every container has a first process, the one Docker started. In this course's containers it's `tini`, a tiny init program that runs `sleep infinity` and reaps orphaned processes:

```console verify=output
$ xargs -0 echo < /proc/1/cmdline
/usr/bin/tini -- sleep infinity
$ ps -o comm= -p 1
tini
```

(`/proc/1/cmdline` separates the arguments with NUL bytes. `xargs -0 echo` prints them with spaces.) Your terminal's shell isn't a child of `tini`. It was started by `docker exec`, which creates a new process *inside the same namespaces and cgroup* as the container. That is all `docker exec` is. And when `tini` exits, the container is over: the kernel destroys the PID namespace and kills everything in it.

There's also only one kernel. `uname -r` prints the Docker Desktop VM's kernel version, as you saw in *Kernel and user space*. The container brings its files and nothing else.

## Ingredient 1: namespaces

Namespaces decide what the process can **see**. Your container has private `mnt`, `uts`, `ipc`, `pid`, `net`, `cgroup` and `time` namespaces, and it shares the VM's `user` namespace (the second exercise of *Namespaces you're already in* showed the inode numbers). Each private namespace is a lie the kernel tells the process:

| Namespace | The lie |
|---|---|
| `pid` | "You and your friends are the only processes, and the first of you is PID 1." |
| `mnt` | "This is the whole filesystem tree." |
| `uts` | "This is your hostname." |
| `net` | "These are your network interfaces." |
| `ipc`, `cgroup`, `time` | the same kind of lie about shared memory, the cgroup tree and the clocks |

Two lessons from now you'll tell these lies yourself, with `unshare`.

## Ingredient 2: a cgroup

Cgroups decide how much the process may **use**. Docker made a cgroup for the container and wrote your limits into its files. The container has a cgroup namespace of its own, so it sees that cgroup as the root of the tree:

```console verify=output
$ cat /proc/self/cgroup
0::/
$ test -f /sys/fs/cgroup/memory.max && echo "the limit files sit right at the top"
the limit files sit right at the top
```

The three limits Docker set (you read them in *cgroup v2 hierarchy*) are plain files:

```bash
cat /sys/fs/cgroup/memory.max /sys/fs/cgroup/cpu.max /sys/fs/cgroup/pids.max
```

## Ingredient 3: capabilities

Even as root in a container, a process doesn't have all of root's powers. The kernel splits root into *capabilities*, and Docker starts a container with a **bounding set** of only 14 of them, the ceiling for every process inside. The first process's set is in `/proc/1/status` as a hexadecimal mask. `capsh --decode` turns it into names:

```console verify=output exit=1
$ capsh --decode=$(awk '/^CapBnd/ { print $2 }' /proc/1/status) | cut -d= -f2 | tr ',' '\n' | wc -l
14
$ capsh --decode=$(awk '/^CapBnd/ { print $2 }' /proc/1/status) | cut -d= -f2 | tr ',' '\n' | grep -c sys_admin
0
```

The second command counts the lines that mention `sys_admin`: zero (`grep -c` exits with status 1 when it counts nothing, so the shell reports a failure there). That's why `unshare`, `mount` and friends were refused in the standard lab, and why the labs of the next lessons add `CAP_SYS_ADMIN`. (Why the ceiling matters, and what *effective* and *permitted* add, is the subject of the *Capabilities* lesson.)

## Ingredient 4: a seccomp filter

The kernel's last guard is a list of system calls the container may not make at all. Docker loads its default profile into every container, and `/proc/self/status` shows it as `Seccomp: 2`, which means "filter mode":

```console verify=output
$ awk '/^Seccomp:/ { print $2 }' /proc/self/status
2
```

The filter blocks, among others, `unshare`, `mount` and `setns` unless the container has `CAP_SYS_ADMIN`, and `pivot_root` always. You'll run into that last one in the by-hand lesson. The *seccomp* lesson shows how such a filter is built.

::exercise[capability-audit]

## Ingredient 5: a root filesystem

The last ingredient decides what the process sees at `/`. Your container's root isn't a disk. It's an **overlay filesystem** that stacks the layers of the image, read-only, under one writable layer that belongs only to this container:

```console verify=output
$ findmnt -no FSTYPE /
overlay
$ findmnt -no OPTIONS / | tr ',' '\n' | sed 's/=.*//' | grep -E '^(lowerdir|upperdir|workdir)$'
lowerdir
upperdir
workdir
```

The three options are what the *Images and layers* lesson explains in detail. For now:

- `lowerdir` is a colon-separated list of **directories on the VM**, one per image layer, topmost first. They're never written to.
- `upperdir` is the container's own writable layer. Everything you create or change in the container ends up there, and `docker rm` deletes it.
- `workdir` is scratch space overlayfs needs on the same filesystem as `upperdir`.

The paths are paths in the VM, not in your container, so you can't open them from here. On a Docker Desktop that uses the containerd image store they look like `/var/lib/desktop-containerd/daemon/io.containerd.snapshotter.v1.overlayfs/snapshots/<number>/fs`. With the classic storage driver they live under `/var/lib/docker/overlay2/`. Either way, the numbers differ per container.

Around the root, a runtime mounts a few more things, which you can see in your own mount table:

```console verify=output
$ for m in /proc /dev /sys /sys/fs/cgroup; do echo "$m $(findmnt -no FSTYPE $m)"; done
/proc proc
/dev tmpfs
/sys sysfs
/sys/fs/cgroup cgroup2
```

`/proc` and `/sys` are windows into the kernel, `/dev` is a small `tmpfs` with the few device files a container needs, and `/etc/hostname`, `/etc/hosts` and `/etc/resolv.conf` are bind mounts of files Docker keeps on the VM.

::exercise[overlay-root]

## The recipe

Put the ingredients together and you have the definition of a container. To start one, a runtime does this, in this order:

1. Prepare a **root filesystem** directory: the image's layers, merged.
2. Create a **cgroup** and write the limits into it.
3. Start a process in new **namespaces** (`clone` with the `CLONE_NEW*` flags).
4. In that process: set the hostname, mount `/proc` and friends, and switch the root to the new filesystem.
5. Drop **capabilities**, load the **seccomp** filter, and `exec` the program.

Nothing in this list needs Docker. The rest of this module walks through the steps: next you'll build the root filesystem from BusyBox, then you'll add namespaces and a cgroup yourself, then turn a directory into an OCI image, and last you'll read about what runc and containerd do for you.

## What you learned

- A container is a normal process, started by a runtime, with a private view (namespaces), a resource ceiling (cgroup), reduced powers (14 capabilities and a seccomp filter) and its own root filesystem.
- Your container's first process is `tini`. `docker exec` adds more processes to the same namespaces and cgroup.
- The root is an `overlay` mount: `lowerdir` holds the image's layers, `upperdir` the container's writable layer, and both live on the VM.
- The bounding set in `/proc/1/status` (`CapBnd`) and the `Seccomp:` line of `/proc/self/status` show the capability set and the filter.
