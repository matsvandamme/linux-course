# Mounting and fstab

A filesystem is just data on a device until it's **mounted**: attached to a directory, so that its files appear under that path. In this lesson you'll mount filesystems yourself, choose mount options that make them safer, reuse directories with bind mounts, and write `/etc/fstab` entries, the file that tells a Linux system what to mount at boot.

This lesson's lab gives your container the `CAP_SYS_ADMIN` capability, which the kernel requires for mounting. Your mounts live in the container's own **mount namespace**: they're real, but nothing outside the container sees them.

> [!LIMITATION]
> There are still no loop devices, so the disk images from earlier lessons can't be mounted here. You'll mount the filesystems that need no device, `tmpfs` and bind mounts, which use exactly the same commands, options and `fstab` format.

## mount and umount

The general form is:

```bash
sudo mount -t TYPE -o OPTIONS SOURCE TARGET
```

- `-t TYPE` is the filesystem type: `ext4`, `xfs`, `vfat`, `tmpfs` and so on. For a disk, `mount` can usually detect it, so `-t` is optional.
- `-o OPTIONS` is a comma-separated list of mount options, covered below.
- `SOURCE` is what to mount: a device such as `/dev/sdb1`, `UUID=…` or `LABEL=…`, or, for filesystems without a device, any name you like.
- `TARGET` is the mount point, an existing directory. Whatever it contained is hidden until you unmount.

`sudo umount TARGET` detaches it again. Note the spelling: **umount**, without the first *n*.

## tmpfs: a filesystem in memory

`tmpfs` keeps its files in the kernel's page cache, in RAM, and can push them out to swap under memory pressure. It's fast and it vanishes at unmount or reboot, which makes it ideal for scratch data. Ubuntu mounts `/run` and `/dev/shm` as tmpfs. Its main options:

| Option | Meaning |
|---|---|
| `size=N` | The maximum size, with a `k`, `m` or `g` suffix, or a percentage of RAM such as `50%`. The default is half of RAM. |
| `nr_inodes=N` | The maximum number of inodes, which limits the number of files. |
| `mode=MODE` | The permissions of the root directory, `1777` by default, like `/tmp`. |

A tmpfs only uses memory for what's actually stored in it; `size` is a limit, not a reservation. In this lab, that memory counts against the container's 256 MiB limit, so keep your tmpfs mounts small.

```console verify=output
$ cd ~/lessons/mounting
$ mkdir -p demo
$ sudo mount -t tmpfs -o size=8m,noexec demo demo
$ findmnt -n -o SOURCE,FSTYPE,OPTIONS demo
demo   tmpfs  rw,noexec,relatime,size=8192k
$ cp /usr/bin/true demo/
$ demo/true || echo "exit status $?"
bash: demo/true: Permission denied
exit status 126
$ sudo umount demo
```

The source name, `demo`, is just a label that shows up in `findmnt` and `df`. The kernel reports the size in KiB, and adds `rw` and `relatime`, which apply unless you say otherwise. And `noexec` works: a perfectly good copy of `true` refuses to run from this filesystem.

To change options on a mounted filesystem, **remount** it: `sudo mount -o remount,size=16m TARGET` grows a tmpfs without losing its contents.

::exercise[tmpfs-scratch]

## Mount options

These options work for (almost) every filesystem type:

| Option | Meaning |
|---|---|
| `ro` / `rw` | Read-only or read-write. `rw` is the default. |
| `noexec` | Programs on this filesystem can't be executed directly. |
| `nosuid` | Set-user-ID and set-group-ID bits, and file capabilities, are ignored. |
| `nodev` | Device files on this filesystem don't work. |
| `relatime` | Update a file's access time only if it's older than its modification or change time. The kernel default since 2.6.30. |
| `noatime` | Never update access times: fewer writes, at the cost of losing "last read" information. |
| `sync` / `async` | Write immediately, or buffer writes. `async` is the default. |
| `defaults` | The kernel's defaults, usually `rw,suid,dev,exec,auto,nouser,async`. |
| `remount` | Change the options of a mounted filesystem. |

`noexec`, `nosuid` and `nodev` are **hardening** options. A partition that ordinary users can write to, such as `/tmp`, `/home` or a USB stick, shouldn't be able to smuggle in a set-user-ID root shell or a device file that exposes a raw disk. Mounting it `nosuid,nodev` removes that risk, and `noexec` makes it harder to run downloaded programs.

> [!WARNING]
> `noexec` doesn't make code impossible to run: `bash demo/script.sh` or `python3 demo/tool.py` still read the file as *data* and run it. It stops only direct execution. Treat it as one layer of defence, not a lock.

Filesystem types add their own options: ext4 has `data=ordered|journal|writeback` and `errors=remount-ro`, vfat has `uid=`, `gid=` and `umask=` because FAT has no owners of its own, and tmpfs has `size=`. `findmnt -o VFS-OPTIONS,FS-OPTIONS` shows the two groups separately.

## Bind mounts

A **bind mount** makes a directory that's already in the tree appear at a second place too. Both paths show the same files: no copy is made.

```console verify=output
$ cd ~/lessons/mounting
$ mkdir -p shelf window
$ echo 'first edition' > shelf/book.txt
$ sudo mount --bind -o ro shelf window
$ cat window/book.txt
first edition
$ echo 'second edition' > shelf/book.txt
$ cat window/book.txt
second edition
$ findmnt -n -o OPTIONS window
ro,relatime,discard,noauto_da_alloc
$ touch window/note.txt || echo "exit status $?"
touch: cannot touch 'window/note.txt': Read-only file system
exit status 1
$ sudo umount window
```

The change made through `shelf` shows up at `window` straight away, because they're the same directory. But the bind mount is read-only, while `shelf` itself stays writable. The other options come from the ext4 filesystem the directory lives on.

> [!NOTE]
> The kernel can't create a read-only bind mount in one step. `mount --bind -o ro` does it for you with two system calls, a bind and then a remount. The classic way spells out the second step: `sudo mount --bind shelf window` followed by `sudo mount -o remount,bind,ro window`. The same `remount,bind` trick can add `nosuid`, `nodev` or `noexec` to a bind mount.

Bind mounts are everywhere once you look: Docker bind-mounts `/etc/hosts`, `/etc/hostname` and `/etc/resolv.conf` into every container, and `findmnt` shows the source directory in brackets. Uses you'll meet in administration:

- exposing part of a filesystem inside a chroot or a container;
- giving a service a read-only view of a directory;
- `--rbind`, which also brings along everything mounted below the source, as `mount --rbind /dev /mnt/dev` does before a `chroot` into a rescue system.

### Mount propagation

Each mount has a **propagation** type, which decides whether mounts made below it are copied to its bind-mounted twins and to other mount namespaces: `shared` copies them both ways, `slave` receives but doesn't send, and `private` does neither. A full systemd installation makes `/` shared; Docker makes a container's mounts private, so nothing you mount here can leak out:

```console verify=output
$ findmnt -n -o PROPAGATION /
private
```

`sudo mount --make-private TARGET` (or `--make-shared`, `--make-slave`, and `--make-rprivate` for a whole subtree) changes it.

::exercise[readonly-bind]

## Busy filesystems

`umount` refuses while anything is using the filesystem: a process's current directory, an open file, or another mount below it.

```bash
cd ~/lessons/mounting/demo
sudo umount ~/lessons/mounting/demo
```

If `demo` is mounted, this fails with *target is busy*, because your own shell is sitting in it. `cd` out and try again. On a real system, `sudo lsof +f -- MOUNTPOINT` or `sudo fuser -vm MOUNTPOINT` show the processes that are holding it. As a last resort, `umount -l` (*lazy*) detaches the filesystem at once and finishes the unmount when the last user lets go.

## /etc/fstab

`/etc/fstab` (*filesystem table*) lists the filesystems to mount at boot, one per line, with six fields separated by spaces or tabs. Lines starting with `#` are comments.

```text
# <file system>                           <mount point>  <type>  <options>                      <dump> <pass>
UUID=7a6d1252-e5ba-4e22-aec9-1e81a0c61ecc /              ext4    errors=remount-ro              0      1
UUID=4C2E-81A9                            /boot/efi      vfat    umask=0077                     0      1
LABEL=data                                /srv/data      xfs     defaults,noatime,nofail        0      2
tmpfs                                     /scratch       tmpfs   size=512m,nosuid,nodev,noexec  0      0
/srv/data/www                             /var/www       none    bind,ro                        0      0
/swapfile                                 none           swap    sw                             0      0
```

| Field | Meaning |
|---|---|
| 1. file system | What to mount: `UUID=…`, `LABEL=…`, `PARTUUID=…`, `PARTLABEL=…`, a device path, a directory for a bind mount, or any name for `tmpfs`. |
| 2. mount point | Where to mount it. For swap, `none`. A space in the path is written `\040`. |
| 3. type | The filesystem type; `swap` for swap, `none` for a bind mount. |
| 4. options | The mount options, comma-separated, as for `mount -o`. Use `defaults` when you have nothing to add. |
| 5. dump | Whether the old `dump` backup tool should back it up. Almost always `0`. |
| 6. pass | The order `fsck` checks filesystems at boot: `1` for the root filesystem, `2` for the others, `0` for never. Use `0` for tmpfs, bind mounts, swap and filesystems that don't need it. |

A few options only make sense in fstab:

- `noauto` means "don't mount at boot or with `mount -a`"; mount it by hand later with `sudo mount TARGET`.
- `nofail` means "if the device is missing, carry on booting". Use it for removable or non-essential disks, or a missing disk will drop the machine into emergency mode.
- `user` lets an ordinary user mount the filesystem; it implies `noexec,nosuid,nodev`.

With an entry in fstab, `mount` needs only one of the two places: `sudo mount /srv/data` looks up the rest. `sudo mount -a` mounts every entry that isn't mounted yet and isn't `noauto`. On systemd systems, a generator turns each line into a `.mount` unit at boot, and options starting with `x-systemd.` tune those units.

### Why UUID= instead of /dev/sdb1?

Device names are handed out in the order the kernel detects disks. Add a disk, move a cable, boot from USB or change the controller, and yesterday's `/dev/sdb` is today's `/dev/sdc`: an fstab line naming `/dev/sdb1` would then mount the wrong filesystem, or nothing. A **UUID** is stored in the filesystem itself, so `UUID=` always finds the right one wherever it's attached. A **LABEL** is easier to read, but you must keep labels unique yourself. `PARTUUID` and `PARTLABEL` name the GPT partition rather than the filesystem inside it, which helps when the filesystem doesn't exist yet. `blkid` and `lsblk -f` show all of them.

### Checking fstab before you reboot

A typo in fstab can make a machine unbootable, so check every change. `findmnt --verify` reads the file and reports, for each entry, whether the mount point exists, whether the source can be found, whether the filesystem type matches what's on the device, and whether the options make sense. `--tab-file` points it at another file, and `--verbose` lists every check, not just problems.

```console verify=output
$ findmnt --verify
Success, no errors or warnings detected
```

Your container's `/etc/fstab` contains nothing but a comment, so it passes. Here's a file with a mistake, a mount point that doesn't exist:

```console verify=output exit=1
$ cd ~/lessons/mounting
$ printf 'demo  /home/learner/lessons/mounting/nowhere  tmpfs  size=4m  0 0\n' > broken-fstab
$ findmnt --verify --tab-file broken-fstab 2>/dev/null
/home/learner/lessons/mounting/nowhere
   [E] unreachable on boot required target: No such file or directory
```

Each problem is listed under its mount point, marked `[E]` for an error or `[W]` for a warning. On standard error, which `2>/dev/null` hides here, a summary follows: `0 parse errors, 1 error, 0 warnings`. Errors make the exit status 1; warnings alone don't. A line with too few fields counts as a *parse error*. Once a file passes, `mount --fstab FILE -a` can even mount its entries, which is a safe way to try out new lines before they go into `/etc/fstab`:

```console verify=output
$ cd ~/lessons/mounting
$ mkdir -p demo
$ printf 'demo  /home/learner/lessons/mounting/demo  tmpfs  size=4m,nosuid,nodev  0 0\n' > demo-fstab
$ findmnt --verify --tab-file demo-fstab
Success, no errors or warnings detected
$ sudo mount --fstab demo-fstab -a
$ findmnt -n -o FSTYPE,OPTIONS ~/lessons/mounting/demo
tmpfs  rw,nosuid,nodev,relatime,size=4096k
$ sudo umount ~/lessons/mounting/demo
```

> [!TIP]
> On a real machine, after editing `/etc/fstab`, run `sudo findmnt --verify` and then `sudo mount -a`. If `mount -a` complains, fix it now, while you still have a working shell. On systemd systems, also run `sudo systemctl daemon-reload` so the generated mount units match the file.

::exercise[fstab-file]

## What you learned

- `mount -t TYPE -o OPTIONS SOURCE TARGET` attaches a filesystem and `umount TARGET` detaches it; *target is busy* means something is still using it.
- tmpfs lives in memory, limited by `size=` and `nr_inodes=`; `noexec`, `nosuid` and `nodev` harden user-writable filesystems; `remount` changes options in place.
- `mount --bind` shows a directory in a second place, and `-o ro` (or `remount,bind,ro`) makes that view read-only.
- `/etc/fstab` has six fields: source, mount point, type, options, dump and pass; `UUID=` survives device renaming, and `nofail` and `noauto` control boot behaviour.
- `findmnt --verify --tab-file FILE` checks an fstab without mounting anything.
