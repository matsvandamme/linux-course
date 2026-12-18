# Creating namespaces

Docker puts your container in new namespaces, but you don't need Docker to do that. The `unshare` command asks the kernel for fresh namespaces and then runs a program inside them, and `nsenter` joins namespaces that already exist. In this lesson you'll build, by hand, the pieces a container runtime strings together.

## The lab: why this one has SYS_ADMIN

Creating most kinds of namespace is a privileged operation: it needs the capability `CAP_SYS_ADMIN`. The standard course container doesn't have it, and Docker's default seccomp profile also blocks the `unshare`, `clone` and `setns` calls that would make namespaces unless `CAP_SYS_ADMIN` is present. In the standard container, even `unshare --user` fails with `Operation not permitted`. This lesson's lab adds the capability:

```console verify=output
$ sudo capsh --print | grep -o cap_sys_admin | sort -u
cap_sys_admin
```

The capability belongs to the container's `root` user, not to `learner`. That's why most commands below start with `sudo`. (The user namespace section shows the one way around that.)

## A UTS namespace: your own hostname

`unshare` takes one flag per namespace type: `--uts`, `--mount`, `--pid`, `--net`, `--ipc`, `--cgroup`, `--time` and `--user`. Everything after the flags is the program to run inside. A new UTS namespace starts with a copy of the old hostname, and changing it affects only that namespace:

```console verify=output
$ sudo unshare --uts sh -c 'hostname nc-demo; hostname'
nc-demo
$ hostname
linuxcourse
```

The shell inside saw `nc-demo`. Once it exited, the namespace had no process left and the kernel removed it. A namespace lives only as long as something uses it: a process in it, an open file descriptor to it, or a bind mount of its `/proc/<pid>/ns/` file.

## A mount namespace: mounts nobody else sees

```console verify=output
$ sudo unshare --mount sh -c 'mount -t tmpfs tmpfs /mnt && touch /mnt/inside && ls /mnt'
inside
$ ls /mnt | wc -l
0
```

The new mount namespace starts with a copy of the old list of mounts. The tmpfs you mounted on `/mnt` exists only in it. `unshare` also makes the new copy's mounts *private*, so that your mount doesn't propagate back to the original namespace. (`--propagation` changes that, and the default is `private`.)

## A PID namespace: PID 1, and why --fork

Now the most surprising one. Ask for a PID namespace, and the process that is inside it thinks it is the first process on the machine:

```console verify=output
$ sudo unshare --pid --fork --mount-proc sh -c 'echo "I am PID $$"; ps -e -o comm='
I am PID 1
sh
ps
```

Three options are doing work here:

- `--pid` creates the PID namespace.
- `--fork` makes `unshare` fork before running the program. A process can't move *itself* into a new PID namespace, only its **children** go into it. So the first child that `unshare` creates becomes PID 1 of the namespace, and that child is what runs `sh`.
- `--mount-proc` mounts a fresh `proc` filesystem over `/proc` (in a new mount namespace, which it implies). `ps` reads `/proc`, so without this it would still list the container's processes, with their old PIDs.

What happens without `--fork`? `unshare` stays in the old PID namespace and executes the program directly, so the program is not PID 1. Only the program's *children* land in the new namespace, and the first of those becomes PID 1. When that first child exits, the kernel can't start any more processes in the namespace, and `fork` fails with `ENOMEM`:

```console verify=output exit=254
$ sudo unshare --pid bash -c '/bin/true; /bin/true; /bin/true'
bash: fork: Cannot allocate memory
```

`Cannot allocate memory` is a misleading message. Nothing ran out of memory. The first `/bin/true` was PID 1 of the namespace, and it exited. When the init process of a PID namespace dies, the kernel kills everything in it and refuses new processes.

The two `/proc/self/ns` links you met earlier explain the rest. `pid` shows the namespace the process is in. `pid_for_children` shows the namespace its children will be born into (and stays empty until the first child exists). After `--pid` without `--fork`, they differ:

```console verify=output
$ sudo unshare --pid sh -c 'sleep 5 & stat -L -c %i /proc/$$/ns/pid /proc/$$/ns/pid_for_children; kill $!' | uniq | wc -l
2
$ stat -L -c %i /proc/self/ns/pid /proc/self/ns/pid_for_children | uniq | wc -l
1
```

(`stat -L -c %i` prints the inode numbers, and `uniq | wc -l` counts how many different ones there are: two namespaces in the first case, one in the second. The background `sleep` is the first child, which gets PID 1 and creates the new namespace's link.)

Finally, the process only *sees* itself as PID 1. From outside, in the container's PID namespace, it still has an ordinary PID. A process can be visible in several PID namespaces at once, with a different number in each. `/proc/<pid>/status` lists them in the line `NSpid:`, outermost first. You'll use that in the exercise.

::exercise[pid-one]

## A user namespace: root that isn't root

A user namespace has its own set of user and group IDs, and the process that creates one gets *all capabilities inside it*. Anyone may create one, which is why it's the key to rootless containers. You don't need `sudo`:

```console verify=output
$ unshare --user id
uid=65534(nobody) gid=65534(nogroup) groups=65534(nogroup)
$ unshare --map-root-user id
uid=0(root) gid=0(root) groups=0(root)
```

With only `--user`, nothing maps the new namespace's IDs to real ones, so the kernel shows the "overflow" IDs, `nobody` and `nogroup` (65534). `--map-root-user` (short form `-r`) writes a mapping so that your own user appears as root. You can read the mapping:

```console verify=output
$ unshare -r cat /proc/self/uid_map | awk '{print $1, $2, $3}'
0 1000 1
```

The three columns are: first ID **inside** the namespace, first ID **outside** (`1000` is `learner`), and the length of the range. So `0 1000 1` reads: "id 0 in here is id 1000 out there, for a range of one id." Files that root creates in the namespace belong to uid 1000 on disk, and the kernel checks every permission against the *outside* IDs.

Being "root" in a user namespace is real, but limited to what the namespace owns. Try changing the hostname, which is owned by the container's original UTS namespace:

```console verify=output exit=1
$ unshare --map-root-user hostname hacked
hostname: you must be root to change the host name
```

You're root, but the hostname isn't *yours*. Create a UTS namespace together with the user namespace, so that the user namespace owns it, and it works without `sudo`:

```console verify=output
$ unshare --map-root-user --uts sh -c 'hostname rootless; hostname'
rootless
```

Combine the user namespace with a PID namespace, and the same rule applies. The command below works because `--fork` makes the process PID 1, and it is root inside:

```console verify=output
$ unshare --map-root-user --pid --fork sh -c 'echo "PID $$, uid $(id -u)"'
PID 1, uid 0
```

> [!WARNING]
> Don't add `--mount-proc` to a user-namespace PID namespace in this container. It fails with `unshare: mount /proc failed: Operation not permitted`. Docker hides parts of the container's own `/proc` (it masks `/proc/kcore`, `/proc/keys` and others with mounts on top). The kernel only lets a user namespace mount a new procfs if the existing one is fully visible, so that it can't be used to look at what was hidden (see `mount_too_revealing()` in `fs/namespace.c`). With real `sudo` there's no such restriction, which is why the earlier PID example used it.

::exercise[userns-root]

## Network, IPC, cgroup and time

The remaining types work the same way. A new network namespace starts without your container's `eth0`, and contains only a loopback device that is down. Combined with `-r`, you can create it without `sudo`:

```console verify=output exit=1
$ unshare --map-root-user --net ip link show eth0
Device "eth0" does not exist.
```

The time namespace gives its processes offsets for two clocks. The offsets go in `/proc/<pid>/timens_offsets`, and `unshare` writes them for you with `--boottime` and `--monotonic`. They apply to the *children* of the process that creates the namespace (hence `--fork`):

```console verify=output
$ unshare -r -T --boottime 86400 --fork cat /proc/self/timens_offsets | awk '{print $1, $2}'
monotonic 0
boottime 86400
```

For a process in that namespace, `uptime` reads one day more. Setting offsets with `sudo` instead of `-r` fails here: it needs `CAP_SYS_TIME`, which Docker doesn't grant.

> [!TIP]
> A network namespace on its own isn't useful until something connects it to the world, using virtual cable pairs (`veth`) and bridges. That is the subject of the *Advanced networking* module.

## Joining namespaces: nsenter

`unshare` creates namespaces. `nsenter` runs a program inside namespaces that **already exist**, by naming a process that is in them. It's close to what `docker exec` does when it puts a new process inside a running container's namespaces.

First leave a process running in its own UTS namespace. The parentheses and `setsid` start it detached, so your shell doesn't keep track of it as a job (you'll start background processes in the exercises with plain `&`):

```console verify=output
$ (setsid sudo unshare --uts --fork sh -c 'hostname nc-lab; exec sleep 1234' </dev/null >/dev/null 2>&1 &)
$ until pgrep -x -f 'sleep 1234' >/dev/null; do sleep 0.2; done
$ pid=$(pgrep -x -f 'sleep 1234')
$ sudo nsenter --target "$pid" --uts hostname
nc-lab
$ hostname
linuxcourse
$ sudo kill "$pid"
```

`--target` (`-t`) names the process whose namespaces to join, and one flag per type picks which: `--uts`, `--mount`, `--pid`, `--net`, `--ipc`, `--cgroup`, `--time` and `--user`. `--all` joins all of them. Without a program on the command line, `nsenter` starts your shell inside them.

Here are the errors you'll actually meet.

**You forgot `sudo`.** Root's namespace links aren't readable by `learner`:

```console verify=output
$ (setsid sudo unshare --uts --fork sh -c 'hostname nc-lab; exec sleep 1235' </dev/null >/dev/null 2>&1 &)
$ until pgrep -x -f 'sleep 1235' >/dev/null; do sleep 0.2; done
$ pid=$(pgrep -x -f 'sleep 1235')
$ nsenter --target "$pid" --uts hostname 2>&1 | sed 's/[0-9][0-9]*/N/g'
nsenter: cannot open /proc/N/ns/uts: Permission denied
$ sudo kill "$pid"
```

**The target belongs to someone else.** `root` in this container can join the namespaces of root's processes, but root lacks `CAP_SYS_PTRACE`, which the kernel wants before it lets you join a process owned by another user. The error says `Invalid argument`, which sounds like a typo in your command. It isn't:

```console verify=output exit=1
$ (setsid sleep 1236 </dev/null >/dev/null 2>&1 &)
$ until pgrep -x -f 'sleep 1236' >/dev/null; do sleep 0.2; done
$ sudo nsenter --target "$(pgrep -x -f 'sleep 1236')" --uts hostname
nsenter: reassociate to namespace 'ns/uts' failed: Invalid argument
```

The target here, `sleep 1236`, belongs to `learner`. From the other direction, `learner` can join the namespaces of a process in a user namespace it created: `nsenter -t <pid> --user --preserve-credentials --uts hostname`. The user namespace has to be joined first, which is the order `nsenter` uses.

**The container lacks SYS_ADMIN.** In the standard container, `setns(2)` is refused even for root, and `nsenter` says `reassociate to namespace ... failed: Operation not permitted`. That's the capability you saw at the start.

::exercise[own-uts]

## What you learned

- `unshare --uts|--mount|--pid|--net|--ipc|--cgroup|--time|--user cmd` runs `cmd` in new namespaces. Without `CAP_SYS_ADMIN` (use `sudo` in this lab), only a user namespace combined with others is possible.
- `--pid` needs `--fork`: a process can't enter a new PID namespace itself, so the first forked child becomes PID 1, and its death makes later forks fail with `ENOMEM`. `--mount-proc` gives it a matching `/proc`.
- `-r` creates a user namespace with your user mapped to root. `uid_map` reads `inside outside count`. You're root inside, but only over what the namespace owns.
- A namespace lives while a process (or a file descriptor, or a bind mount) uses it.
- `nsenter -t PID --uts --mount ...` joins existing namespaces. It needs `sudo`, and it only reaches root's processes here, because the container lacks `CAP_SYS_PTRACE`.
