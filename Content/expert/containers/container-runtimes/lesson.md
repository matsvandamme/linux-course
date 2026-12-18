# Container runtimes

In the last three lessons you were the container runtime. You made a root filesystem, you called `unshare` and `chroot`, and you wrote numbers into cgroup files. Real runtimes do the same, in the same order, but they read their instructions from a *file* and not from your head, and they come in layers: the program you type `docker run` into is several programs away from the kernel. This lesson maps that landscape, and ends with you writing one of those instruction files.

> [!LIMITATION]
> This course container has no container runtime: no `runc`, no `containerd`, no Docker CLI. So nothing in this lesson *runs* a configuration file. You'll read real ones, write one, and check its structure with `jq`. What you learned in the last lessons is what makes them mean something.

## Two specifications

The **Open Container Initiative** (OCI) defines the formats that let container tools work together. You've built an image in the format of the first one; the second is the one for this lesson:

- The **Image Specification** says what an image looks like: layers, a config, a manifest, an index. You met it in *Images and layers*.
- The **Runtime Specification** says what a *runtime* receives and what it has to do with it. The input is a **bundle**: a directory with a root filesystem (conventionally called `rootfs`) and a file called `config.json` next to it.

Between the two sits a conversion that the image specification describes in three steps: follow the index to a manifest, apply the layers to a directory, and translate the image's config (its `Cmd`, `Env`, ...) into a runtime `config.json`. Docker and containerd do exactly this when you run an image. Then a **runtime** takes the bundle and starts the container.

The runtime specification also defines the lifecycle. The runtime offers the operations `create`, `start`, `kill`, `delete` and `state`, and a container is in one of four states: `creating`, `created`, `running` or `stopped`. The split of `create` and `start` is worth noticing. `create` builds everything the configuration asks for (namespaces, cgroup, mounts, the rootfs) while the user's program doesn't run yet. `start` then runs it. You did both in a single `unshare ... chroot` command.

## What is in config.json

A runtime configuration is a JSON file. Here is a complete, small one. It's the kind of file `runc spec` generates a template of, trimmed to what this course has covered. Setup saved this very file as `~/lessons/container-runtimes/example-config.json`:

```text
{
  "ociVersion": "1.0.2",
  "process": {
    "terminal": false,
    "user": { "uid": 0, "gid": 0 },
    "args": ["/bin/sh", "-c", "echo hello from the container"],
    "env": ["PATH=/bin:/usr/bin", "TERM=xterm"],
    "cwd": "/",
    "capabilities": {
      "bounding": ["CAP_KILL", "CAP_NET_BIND_SERVICE"],
      "effective": ["CAP_KILL", "CAP_NET_BIND_SERVICE"],
      "permitted": ["CAP_KILL", "CAP_NET_BIND_SERVICE"]
    },
    "noNewPrivileges": true
  },
  "root": { "path": "rootfs", "readonly": true },
  "hostname": "ct-example",
  "mounts": [
    { "destination": "/proc", "type": "proc", "source": "proc" },
    { "destination": "/dev", "type": "tmpfs", "source": "tmpfs",
      "options": ["nosuid", "strictatime", "mode=755", "size=65536k"] },
    { "destination": "/sys", "type": "sysfs", "source": "sysfs",
      "options": ["nosuid", "noexec", "nodev", "ro"] }
  ],
  "linux": {
    "namespaces": [
      { "type": "pid" }, { "type": "network" }, { "type": "ipc" },
      { "type": "uts" }, { "type": "mount" }, { "type": "cgroup" }
    ],
    "resources": {
      "memory": { "limit": 134217728 },
      "pids": { "limit": 32 },
      "cpu": { "quota": 50000, "period": 100000 }
    },
    "maskedPaths": ["/proc/kcore", "/proc/keys"],
    "readonlyPaths": ["/proc/sys"]
  }
}
```

Every part is something you've done by hand, or seen in your own container:

| Field | Meaning | In your hand-made container |
|---|---|---|
| `ociVersion` | The spec version the file follows, in semantic-version form. **Required.** | n/a |
| `root.path`, `root.readonly` | The root filesystem, relative to the bundle or absolute, and whether it's mounted read-only. | `chroot rootfs` |
| `process.args`, `env`, `cwd` | The program to execute, its environment and working directory. `args[0]` is looked up like `execvp` does. | the command after `chroot rootfs` |
| `process.user` | `uid` and `gid` **numbers** (names are resolved by tools above the runtime, from `/etc/passwd`). | `chroot --userspec` |
| `process.capabilities` | Capability sets, as `CAP_` names in capital letters: `bounding`, `effective`, `permitted`, `inheritable`, `ambient`. | the 14 capabilities of your container |
| `process.noNewPrivileges` | Sets the `no_new_privs` flag, so that `execve` can never gain privileges. | n/a |
| `hostname` | The hostname inside the UTS namespace. | `hostname ct-demo` |
| `mounts` | Extra mounts into the new root: `destination`, `type`, `source` and `options`. | `--mount-proc` |
| `linux.namespaces` | Which namespaces to create (an entry with only a `type`) or join (an entry with a `path`, like `nsenter`). | `unshare --pid --uts ...` |
| `linux.resources` | cgroup limits: `memory.limit` in bytes, `pids.limit`, `cpu.quota` and `cpu.period`. The runtime writes them into the cgroup files. | `memory.max`, `pids.max` |
| `linux.maskedPaths`, `readonlyPaths` | Paths the runtime hides (bind-mounting `/dev/null` over files) or makes read-only. | the `tmpfs` mounts over `/proc/kcore` in your mount table |
| `linux.seccomp` | A seccomp filter: a `defaultAction`, and a list of `syscalls` with an `action`. | `Seccomp: 2` |

Two traps in the table are worth remembering. The namespace types in the specification are spelled `pid`, `network`, `mount`, `ipc`, `uts`, `user`, `cgroup` and `time`. Not `net` or `mnt`, which are the names the kernel's `/proc/<pid>/ns` and `unshare` use. And `process.args` has to have at least one entry on Linux.

Read the example with `jq`:

```console verify=output
$ cd ~/lessons/container-runtimes
$ jq -r '.hostname, .root.path' example-config.json
ct-example
rootfs
$ jq -r '.linux.namespaces[].type' example-config.json | tr '\n' ' '; echo
pid network ipc uts mount cgroup 
$ jq '.linux.resources.memory.limit / 1048576' example-config.json
128
$ jq -r '.process.capabilities.bounding | join(" ")' example-config.json
CAP_KILL CAP_NET_BIND_SERVICE
```

(The memory limit is in bytes, so 134217728 is 128 MiB. A runtime turns it into `memory.max` in the container's cgroup.)

## The stack: Docker, containerd, shim, runc

Nobody types `config.json`. What happens when you press Enter after `docker run`?

1. **The Docker CLI** sends the request to the Docker daemon, `dockerd`, through its API. `dockerd` owns the user-facing parts: the API, builds, volumes and networks.
2. **containerd** is the next layer, a daemon whose README calls it an industry-standard container runtime: it manages the complete container lifecycle of its host system, from image transfer and storage to container execution and supervision. It pulls the image, unpacks the layers with a **snapshotter** (the overlayfs one makes the `lowerdir`/`upperdir` mounts you built), and prepares the bundle. It doesn't start containers itself.
3. **containerd-shim-runc-v2**, the *shim*, is what containerd launches for the container. The shim listens on a socket for containerd's commands and runs the runtime engine. It's a long-lived process that stays next to the container, so containerd can be restarted without touching running containers, and containerd's own design notes say one shim can serve several containers.
4. **runc** is the OCI runtime, the *engine*. Its README describes it as a CLI tool for spawning and running containers on Linux according to the OCI specification. It reads `config.json`, creates the namespaces and cgroup, sets up the rootfs and the mounts, applies capabilities and the seccomp filter, and finally `exec`s the container's program. That's the sequence you followed by hand.

You can see the traces in your own container. If your Docker Desktop uses the containerd image store, the `lowerdir` paths of your root mount mention containerd's overlayfs snapshotter:

```bash
findmnt -no OPTIONS / | tr ',' '\n' | grep -o 'io.containerd.snapshotter.v1.overlayfs' | head -n 1
```

With the older classic storage driver you'd see `/var/lib/docker/overlay2` instead. Which one you have doesn't change anything else in this module.

Other runtimes fit the same slots, because they implement the same specification. `crun` is an OCI runtime written in C, aimed at being fast and light on memory. **Podman** is a different engine for OCI containers and pods with no central manager daemon, and it can run containers rootless.

### What Docker Desktop adds on a Mac

Containers need a Linux kernel, and macOS isn't one. Docker Desktop runs a **Linux virtual machine** (the docs say VMMs "power the Linux VM that runs containers"), and the whole stack above lives inside it: `dockerd`, containerd, the shims, runc and your containers. Your Mac's files and network reach the VM through sharing layers. This is why `uname -r` in your container prints the VM's kernel, and why the first lessons of this module said that a container shares *the VM's* kernel, not your Mac's:

```console verify=output
$ uname -r | sed 's/.*-//'
linuxkit
```

## Rootless containers

Everything so far assumed that the runtime runs as root. A **rootless** runtime runs entirely as an ordinary user. The key is the **user namespace**: inside it, a process can be root (UID 0) and have all capabilities, while the kernel keeps checking real permissions against the *outer* IDs. In a user namespace you can create all the other namespace types, which is why an unprivileged user can build a container at all.

The user namespace needs an ID mapping, in `/proc/<pid>/uid_map`: lines of *first ID inside*, *first ID outside*, and *how many*. You met a one-line mapping, `0 1000 1`, in *Creating namespaces*: your own user as root, and only that one. A container needs more IDs than one, because its files belong to several users (`root`, `www-data`, ...). An unprivileged process may only map its *own* ID, so for the rest it needs help from two small **setuid-root helper programs**, `newuidmap` and `newgidmap` (the package `uidmap`). They write mappings for ranges that the administrator has given the user in `/etc/subuid` and `/etc/subgid`: *user:first:count* means "this user may use `count` IDs starting at `first`".

```console verify=output
$ cat /etc/subuid
learner:100000:65536
$ stat -c '%A %U' /usr/bin/newuidmap /usr/bin/newgidmap
-rwsr-xr-x root
-rwsr-xr-x root
```

The `s` in `-rwsr-xr-x` is the setuid bit: when you run `newuidmap` it runs as root, checks `/etc/subuid`, and writes the map. Docker's rootless mode documentation lists exactly these two binaries as the only ones with setuid bits or file capabilities that it uses, and says `/etc/subuid` and `/etc/subgid` should contain at least 65,536 subordinate IDs for the user. A rootless runtime ends up with a mapping like this one, for the user `learner`:

```text
container UID   host UID    count
0               1000        1          (your own user, as root)
1               100000      65536      (the range from /etc/subuid)
```

So root in a rootless container is *you* on the host, and `www-data` (UID 33) in the container is host UID 100032. Escaping the container gets an attacker your privileges, no more.

::exercise[uid-mapping]

> [!LIMITATION]
> The standard lab can't create a user namespace at all: the system call is refused, as it is for any process without `CAP_SYS_ADMIN`. Docker's default seccomp profile gates `unshare` on that capability, so this is the container's own restriction and not one of rootless mode. In *Creating namespaces*, where the lab has `CAP_SYS_ADMIN`, you did create user namespaces with `unshare --map-root-user`. Here you only get the refusal:

```console verify=output exit=1
$ unshare --user true
unshare: unshare failed: Operation not permitted
```

Rootless containers have costs. Whatever needs real root is out of reach: resource limits normally need the cgroup tree to be *delegated* to the user, because only root may write to it, and networking usually goes through a user-space helper instead of kernel devices. That's the trade for not running a root daemon.

## Writing a runtime config

Setup prepared a bundle, `~/lessons/container-runtimes/bundle`: a `rootfs` directory and a task. Write a `config.json` that follows the specification and the task, based on the example above. No runtime in this container will start it, so the check inspects its structure with `jq`. A runtime reads the same fields.

::exercise[write-config]

## What you learned

- The OCI image spec says what an image is. The runtime spec says what a runtime receives: a bundle with `rootfs` and `config.json`. The operations are `create` (build the environment) and `start` (run the program), and a container is `creating`, `created`, `running` or `stopped`.
- `config.json` has `ociVersion`, `root`, `process` (args, env, user, capabilities), `hostname`, `mounts`, and `linux` (namespaces, cgroup resources, seccomp, masked paths). Every field is something you did by hand. Spec names differ from kernel names: `network` and `mount`, not `net` and `mnt`.
- `docker run` goes through `dockerd`, containerd (images, snapshots, lifecycle), a shim per container and runc, which creates the namespaces and cgroup and `exec`s the program. Docker Desktop on a Mac runs all of it in a Linux VM.
- Rootless containers use a user namespace plus `newuidmap`/`newgidmap` and the ranges in `/etc/subuid` and `/etc/subgid`. Container root is your own user on the host.
