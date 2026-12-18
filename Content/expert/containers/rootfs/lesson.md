# Building a root filesystem

When a container starts, the first thing the runtime does is prepare a directory: the *root filesystem* (or *rootfs*), the image's layers merged into one tree. The process then sees that directory as `/`. Nothing about it is magic. A rootfs is a normal directory with the files a program needs, and it can be tiny. In this lesson you'll build one from a single static program, and see what the process inside is missing.

## The root directory belongs to the process

Every process has a root directory, the place where its absolute paths start. You can see it in `/proc`:

```console verify=output
$ readlink /proc/self/root
/
```

The system call `chroot(2)` changes it for the calling process and for the children it creates afterwards. The command `chroot DIR PROGRAM` calls it and then runs the program. Changing the root needs the capability `CAP_SYS_CHROOT`, which Docker's default set includes, so `sudo chroot` works in this container. (The `sudo` isn't about passwords here. The capability belongs to root, not to `learner`.)

After the call, a path like `/etc/passwd` means `DIR/etc/passwd`, and the process has no way to name a file outside `DIR` any more. For that to be useful, `DIR` must hold everything the program needs.

## A rootfs the size of one file: BusyBox

BusyBox is one program that behaves like hundreds of small ones. It looks at the name it was started under (`argv[0]`) and acts as that tool: `sh`, `ls`, `cat`, `ps`, `id` and so on. The pieces are called *applets*. The Ubuntu package `busybox-static` is installed in this course's container, and *static* matters: the program contains everything it needs, with no shared libraries:

```console verify=output
$ ldd /usr/bin/busybox 2>&1 | sed 's/^[[:space:]]*//'
not a dynamic executable
$ busybox --list | grep -x -E 'sh|ls|cat|id|ps' | sort | tr '\n' ' '
cat id ls ps sh 
```

A static program can run in a directory with nothing else in it. Build the skeleton of a root filesystem in your lesson folder. I'll call this one `demo`; the exercise below uses the name `rootfs`:

```console verify=output
$ cd ~/lessons/rootfs
$ mkdir -p demo/{bin,etc,proc,sys,dev,tmp,root}
$ cp /usr/bin/busybox demo/bin/
$ ls demo
bin
dev
etc
proc
root
sys
tmp
```

The directories `proc`, `sys` and `dev` stay empty for now. They're *mount points*: the runtime mounts the kernel's `/proc` and `/sys` and a small `/dev` onto them. Without them, there would be nowhere to put those mounts.

BusyBox can create its own applet links: `busybox --install -s DIR` makes a symbolic link in `DIR` for every applet, all pointing at the `busybox` binary. Try it the obvious way:

```console verify=output exit=127
$ cd ~/lessons/rootfs
$ ./demo/bin/busybox --install -s demo/bin
$ readlink demo/bin/sh
/home/learner/lessons/rootfs/demo/bin/busybox
$ sudo chroot demo /bin/sh -c 'echo hello'
chroot: failed to run command ‘/bin/sh’: No such file or directory
```

This is the classic mistake. The links were created with the **absolute path of the binary as seen from outside**. Inside the chroot, that path doesn't exist, so `/bin/sh` is a dangling link, and `chroot` reports `No such file or directory` about a file you can see with `ls`. (The kernel looks up the link's target, and it can't find it.)

A symbolic link's target is always resolved inside the process's own root. So create the links *from inside* the new root, where the binary is simply `/bin/busybox`. A static program runs happily as the first thing in a chroot:

```console verify=output
$ cd ~/lessons/rootfs
$ find demo/bin -type l -delete
$ sudo chroot demo /bin/busybox --install -s /bin
$ readlink demo/bin/sh
/bin/busybox
$ sudo chroot demo /bin/sh -c 'echo hello'
hello
```

You now have a working root filesystem: one 1.9 MB file and a few hundred links.

## Names live in files

The kernel only knows numeric user IDs. Names come from `/etc/passwd`, and the rootfs has none yet, so tools that print names complain. Try `id -un` inside it and it answers `unknown ID 0`:

```bash
sudo chroot demo /bin/sh -c 'id -un'
```

Add two accounts: root and a guest. `chroot` can also switch user, with `--userspec=UID:GID`, and the name it shows comes from the **rootfs's own** `/etc/passwd`, not from your container's:

```console verify=output exit=1
$ cd ~/lessons/rootfs
$ printf 'root:x:0:0:root:/root:/bin/sh\nct-guest:x:1000:1000:guest:/tmp:/bin/sh\n' > demo/etc/passwd
$ sudo chroot demo /bin/sh -c 'id -un'
root
$ sudo chroot --userspec=1000:1000 demo /bin/sh -c 'id -un; pwd'
ct-guest
/
$ grep -c ct-guest /etc/passwd
0
```

The last command (`grep -c` exits with status 1 when it finds no match) shows that `ct-guest` doesn't exist in your container: the name came from the new root. This is also why a container image can ship users the host has never heard of.

::exercise[build-rootfs]

## What the process can and can't see

A chroot changes **only** the root directory. Everything else is shared with your container: it's the same kernel, the same hostname, the same process table, the same network.

```console verify=output
$ cd ~/lessons/rootfs
$ [ "$(sudo chroot demo /bin/uname -r)" = "$(uname -r)" ] && echo "same kernel"
same kernel
$ sudo chroot demo /bin/hostname
linuxcourse
```

The rootfs has no `/proc`, and many tools read it. `ps` prints just a header, because it finds no process directories:

```console verify=output
$ cd ~/lessons/rootfs
$ sudo chroot demo /bin/ps
PID   USER     COMMAND
```

The fix is to mount a `proc` filesystem on `demo/proc`. In this container that isn't allowed, because mounting needs `CAP_SYS_ADMIN`:

```console verify=output
$ sudo mount -t proc proc ~/lessons/rootfs/demo/proc 2>&1 | head -n 1
mount: /home/learner/lessons/rootfs/demo/proc: permission denied.
```

> [!LIMITATION]
> The standard lab can't mount anything, so a chroot here has an empty `/proc`. In the next lesson the lab has `CAP_SYS_ADMIN`, and you'll mount `/proc` in a new mount namespace.

## Device files

`/dev` is the other directory a program expects. Device files are special files that name a driver by two numbers, the *major* and *minor* device number. Look at `/dev/null` in your container, a character device with numbers `1, 3`:

```console verify=output
$ ls -l /dev/null | awk '{ print $1, $5, $6 }'
crw-rw-rw- 1, 3
```

`mknod` creates the same file anywhere. It needs `CAP_MKNOD`, which the default set includes, and `c` means character device:

```console verify=output
$ cd ~/lessons/rootfs
$ sudo mknod -m 666 demo/dev/null c 1 3
$ stat -c '%F %t:%T' demo/dev/null
character special file 1:3
$ sudo chroot demo /bin/sh -c 'echo "into the void" > /dev/null && echo written'
written
```

A real runtime creates a handful of these (`null`, `zero`, `full`, `random`, `urandom`, `tty`), or mounts a fresh `tmpfs` on `/dev` and bind-mounts the host's devices into it.

## Programs that need libraries

BusyBox is the easy case. Most programs are *dynamically linked*: they need shared libraries, and the dynamic loader (the "interpreter" the kernel runs first) to load them, and all of those must exist in the new root. `ldd` lists what a program needs:

```bash
ldd /usr/bin/jq
```

You'll see the library names, the paths they were found at, and the loader (`ld-linux-...`). The loader's name and the library folder depend on the CPU architecture of your Mac, so don't copy the names from someone else's output. Let `ldd` supply the paths. The options of `cp` that matter here are `--parents`, which recreates the source's directory structure below the destination, so `/lib/x/libc.so.6` lands in `demo/lib/x/libc.so.6`:

```console verify=output
$ cd ~/lessons/rootfs
$ for f in /usr/bin/jq $(ldd /usr/bin/jq | grep -o '/[^ ]*'); do sudo cp --parents "$f" demo; done
$ sudo chroot demo /usr/bin/jq -n '6 * 7'
42
```

The `grep -o '/[^ ]*'` keeps every absolute path in `ldd`'s output: the libraries and the loader (it skips `linux-vdso`, a library the kernel injects, with no file behind it). If you forget one, the failure looks like `No such file or directory` for a file that clearly exists. That message is about the *loader*, which the kernel can't find in the new root.

This is also why container images for real programs are bigger than BusyBox: they bring the libraries, the loader and the data files the program reads, and the usual way to get all of those is to take a ready-made rootfs from a distribution.

::exercise[dynamic-binary]

## What you learned

- A root filesystem is a directory. The process's root is a per-process property (`/proc/<pid>/root`), set by `chroot(2)`. That needs `CAP_SYS_CHROOT`, which Docker grants by default.
- A static program like BusyBox needs nothing else. `chroot DIR /bin/busybox --install -s /bin` creates links that are valid *inside* the root. Created from outside, they dangle.
- Names come from the rootfs's own `/etc/passwd`. `chroot --userspec=UID:GID` switches user.
- A chroot only changes the root directory. The kernel, hostname and process table are still shared, `/proc` is empty, and mounting needs `CAP_SYS_ADMIN`.
- Dynamic programs need their libraries and the loader. `ldd` lists them, and `cp --parents` copies them with their paths.
