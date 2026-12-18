# Namespaces you're already in

A container isn't a small virtual machine. It's an ordinary Linux process (or a few) that the kernel has told lies to: "the hostname is this", "you are process 1", "this is the whole filesystem". Each kind of lie is a **namespace**. In this lesson you'll look at the namespaces your own terminal lives in right now. They're the same ones every Docker container gets.

## What a namespace is

A namespace wraps one global system resource so that the processes inside it see their own private copy. Change the resource inside, and processes outside don't notice. Linux has eight kinds:

| Type | Flag | What it isolates |
|---|---|---|
| `mnt` | `CLONE_NEWNS` | The list of mount points, so the filesystem tree |
| `uts` | `CLONE_NEWUTS` | Hostname and NIS domain name |
| `ipc` | `CLONE_NEWIPC` | System V IPC objects and POSIX message queues |
| `pid` | `CLONE_NEWPID` | Process IDs |
| `net` | `CLONE_NEWNET` | Network devices, IP addresses, routing, ports |
| `user` | `CLONE_NEWUSER` | User and group IDs (and who has which capabilities) |
| `cgroup` | `CLONE_NEWCGROUP` | The root directory of the cgroup hierarchy a process sees |
| `time` | `CLONE_NEWTIME` | The boot-time and monotonic clocks |

The flags are what programs pass to `clone(2)` or `unshare(2)` to create a namespace. You'll use the `unshare` command with them in the next lesson. Every process is in exactly one namespace of each type.

> [!NOTE]
> Namespaces decide what a process can **see**. They don't limit how much it can **use**. That's the job of cgroups, which the last three lessons of this module cover.

## Your shell's namespaces

The kernel shows a process's namespaces as symbolic links in `/proc/<pid>/ns/`. `/proc/self` always means "the process that is looking", so these are your own:

```console verify=output
$ ls /proc/self/ns
cgroup
ipc
mnt
net
pid
pid_for_children
time
time_for_children
user
uts
```

There are eight namespace types, but ten links. `pid_for_children` and `time_for_children` show the namespace that *children* of the process will be created in. For most processes it's the same as the process's own. You'll see a process where it differs in the next lesson.

## The inode number is the identity

Look at what a link points at:

```bash
ls -l /proc/self/ns/net
readlink /proc/self/ns/net
```

The target isn't a path. It reads like `net:[4026533102]`: the namespace type and an **inode number**. (The number you get will differ from this one, and differs between containers.) The inode number is the namespace's identity: two processes are in the same namespace exactly when the numbers match.

```console verify=output
$ readlink /proc/self/ns/net | cut -d: -f1
net
$ [ "$(readlink /proc/self/ns/net)" = "$(sh -c 'readlink /proc/self/ns/net')" ] && echo same
same
```

Two different processes (your shell's `readlink`, and one started by `sh`) report the same network namespace, because a child is born into its parent's namespaces.

Now compare with PID 1, the first process of your container. It's started as root, and you aren't root, so the kernel refuses to show you its links:

```console verify=output exit=2
$ ls /proc/1/ns
ls: cannot open directory '/proc/1/ns': Permission denied
```

Reading another user's `/proc/<pid>/ns` links needs the right to *ptrace* that process, and ordinary users don't have it for root's processes. Use `sudo` (you have passwordless sudo here):

```console verify=output
$ [ "$(sudo readlink /proc/1/ns/net)" = "$(readlink /proc/self/ns/net)" ] && echo "same network namespace as PID 1"
same network namespace as PID 1
```

> [!NOTE]
> Even `root` inside a Docker container lacks `CAP_SYS_PTRACE`. As root you can read the ns links of other **root** processes, but not those of processes owned by other users. You'll meet this again when you use `nsenter`.

::exercise[net-inode]

## Listing namespaces: lsns

`lsns` (from util-linux) lists the namespaces it finds by scanning `/proc`:

```bash
lsns
```

Each line is one namespace. `NS` is the inode number, `TYPE` the kind, `NPROCS` how many of the processes it could see are in it, `PID` the lowest PID among them, and `COMMAND` that process's command line. Here is the list of types it reports for your container:

```console verify=output
$ lsns --noheadings --output TYPE | sort -u
cgroup
ipc
mnt
net
pid
time
user
uts
```

Use `lsns -t net` to filter to one type.

> [!LIMITATION]
> On a normal host you would run `sudo lsns` to see every namespace of every process. In this container that fails with `lsns: Unsupported ioctl NS_GET_USERNS` as soon as another user's processes exist, because the container has no `CAP_SYS_PTRACE` (the same missing capability as above). So you run `lsns` as yourself. It sees your own processes properly. For root's processes it can't read the namespace links, so it prints placeholder numbers (such as `4000081`) in extra `mnt` rows. Those are not real inodes; ignore them.
>
> One more trap: `lsns -p <pid>` on a process you can't inspect can spin forever at 100% CPU. If a command seems stuck, press `Ctrl-C`.

## What the container is isolated from

Docker created your container's namespaces when it started it. Here is what each one means from where you sit:

```console verify=output
$ hostname
linuxcourse
$ ps -o comm= -p 1
tini
$ cat /proc/self/cgroup
0::/
$ ls /sys/class/net | grep -E '^(eth0|lo)$'
eth0
lo
$ findmnt -no FSTYPE /
overlay
```

- **uts:** the hostname is `linuxcourse`, the value Docker set for this container. The VM's own hostname is different, and changing yours wouldn't touch it.
- **pid:** `ps` shows a tiny process table, and process 1 is `tini`, a small init program that reaps orphaned processes. In the VM, PID 1 is something else entirely.
- **cgroup:** `/proc/self/cgroup` says `0::/`. In the VM, your shell's real cgroup path is long, with the container's id in it. The cgroup namespace makes the container's own cgroup look like the root.
- **net:** the container has its own interfaces: a loopback `lo` and `eth0`, which is one end of a virtual cable to the VM.
- **mnt:** the root filesystem is a layered `overlay` built from the image, and not the VM's disk.
- **ipc** keeps System V shared memory and message queues apart. **time** lets a container have its own boot-time offsets. You'd rarely notice either.
- **user:** this one is *not* private, as the next exercise shows.

### How the VM would compare

You're inside the container, so you can only see your own namespaces. Someone standing in the Linux VM that Docker Desktop runs would see more. They'd compare `/proc/<pid>/ns` links of a container process with those of the VM's PID 1. They'd find different inode numbers for `mnt`, `uts`, `ipc`, `pid`, `net`, `cgroup` and `time`, and that difference is exactly what "the container is isolated" means. Running `docker run --net=host` or `--pid=host` removes that difference for one namespace: the container then uses the VM's own namespace, with the same inode number.

> [!LIMITATION]
> The course container can't look at the VM from outside, so you can't run that side-by-side comparison here. What you can see is the pattern: the VM's initial namespaces have small, fixed inode numbers, and the kernel gives every namespace created later a larger one.

The initial namespaces of the kernel (the ones the VM booted with) have fixed inode numbers, defined in the kernel source (`PROC_*_INIT_INO` in `include/linux/proc_ns.h`). They all start with `4026531`; for example, the initial user namespace is always `4026531837`. Namespaces created later get larger numbers.

::exercise[shared-with-vm]

## What you learned

- A namespace gives processes a private view of one resource. The eight types are `mnt`, `uts`, `ipc`, `pid`, `net`, `user`, `cgroup` and `time`. A container is a set of them plus cgroups.
- `/proc/<pid>/ns/*` shows a process's namespaces. The inode number in the link is the namespace's identity: same number, same namespace.
- You need `sudo` to read root's links, because the container lacks `CAP_SYS_PTRACE`. `lsns` lists the namespaces of the processes you can inspect.
- A standard Docker container has private `mnt`, `uts`, `ipc`, `pid`, `net`, `cgroup` and `time` namespaces, but shares the VM's initial `user` namespace.
