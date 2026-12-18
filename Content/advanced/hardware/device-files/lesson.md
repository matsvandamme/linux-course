# Device files

Programs never talk to hardware directly: only the kernel does. So how does `cat` read a disk, or `echo` write to a terminal? Through **device files**, special entries in the filesystem that look like files but lead straight into a kernel driver. This is the heart of the Unix idea that *everything is a file*: the same `open`, `read` and `write` calls work on a text file, a terminal and a disk.

## A file that is really a door

List a few entries from `/dev`, the directory where device files live, with `stat`. The format `%F` prints the file type, and `%Hr:%Lr` prints two numbers you'll meet in a moment:

```console verify=output
$ stat -c '%n: %F %Hr:%Lr' /dev/null /dev/zero /dev/full /dev/random /dev/urandom /dev/tty
/dev/null: character special file 1:3
/dev/zero: character special file 1:5
/dev/full: character special file 1:7
/dev/random: character special file 1:8
/dev/urandom: character special file 1:9
/dev/tty: character special file 5:0
```

A device file has no contents on disk and its size is always 0. What it stores is a **type** and a pair of **numbers**. When a program opens it, the kernel uses those three facts to pick the driver that handles every later `read` and `write`.

These six exist on every Linux system, and each driver does something simple:

| File | What the driver does |
|---|---|
| `/dev/null` | Discards everything written; reading returns end-of-file at once. |
| `/dev/zero` | Discards writes; reading returns an endless stream of zero bytes. |
| `/dev/full` | Every write fails with "No space left on device", which is handy for testing error handling. |
| `/dev/random`, `/dev/urandom` | Random bytes from the kernel's random number generator. Since Linux 5.6, `/dev/random` only blocks during early boot. |
| `/dev/tty` | The controlling terminal of whichever process opens it. |

Try two of them:

```console verify=output exit=1
$ head -c 8 /dev/zero | od -An -tx1
 00 00 00 00 00 00 00 00
$ echo hello > /dev/full
bash: echo: write error: No space left on device
```

`od -An -tx1` prints bytes in hexadecimal, so you can see the eight zero bytes. The write to `/dev/full` failed because the driver *said so*: there is no disk that filled up.

## Character and block devices

The first letter of `ls -l` (and `%F` in `stat`) tells you which of two kinds a device is:

- **Character devices** (`c`) transfer a stream of bytes, in whatever amounts the program asks for. Terminals, serial ports, mice, sound cards and the memory devices above are character devices.
- **Block devices** (`b`) are storage. The kernel reads and writes them in fixed-size blocks through its page cache and I/O scheduler, so programs can seek anywhere and the kernel can merge and reorder requests. Disks, partitions, SD cards and RAM disks are block devices.

Network cards are the famous exception: they have no device file at all. You reach them through sockets and names like `eth0` instead.

## Major and minor numbers

The two numbers form the **device number**:

- The **major** number selects the driver. Major 1 for character devices is the kernel's *memory devices* driver, which implements `null`, `zero`, `full`, `random` and more.
- The **minor** number tells that driver which of its devices you mean: 3 is `null`, 5 is `zero`, 7 is `full`.

The kernel keeps the list of registered majors in `/proc/devices`, with separate sections for character and block devices:

```console verify=output
$ grep -w mem /proc/devices
  1 mem
```

The official registry of numbers is the kernel document *Linux allocated devices* (`admin-guide/devices.txt`). It assigns, for example, character 1:3 to `/dev/null`, character 5:0 to `/dev/tty`, and block major 8 to SCSI disks, where `sda` is 8:0, `sdb` 8:16 and each disk gets 16 minors for itself and its partitions. Most modern drivers ask for a free major number dynamically instead, so a virtio disk's major can differ from one kernel to the next. Never hard-code those: read them from the system.

> [!WARNING]
> The **type is part of the identity**. Block device 1:5 isn't `/dev/zero` at all: block major 1 is the RAM disk driver, so `b 1 5` means `/dev/ram5`. Always compare the type letter as well as both numbers.

::exercise[zero-twin]

## Where block devices hide in this container

Look at `/dev` in your terminal and you'll find no disks at all, only the handful of character devices above plus `pts/` for terminals. On a normal system `/dev` is a *devtmpfs*: the kernel creates a node for every device it finds, and udev then adjusts permissions and adds friendly symlinks. A container gets a small private `/dev` instead (here a plain `tmpfs`), so it can't see the host's disks.

The kernel still knows about the disks, and so does `lsblk`, which reads `/sys`. Its `MAJ:MIN` column shows each disk's device number, and so does the `dev` file of each disk in `/sys/block`:

```bash
lsblk
cat /sys/block/vda/dev
```

On Docker Desktop you'll see `vda`, a virtio disk, with major 254 on current kernels. That major is dynamic, as `grep virtblk /proc/devices` confirms: virtio disks aren't in the static registry at all.

## Making device files with mknod

Device files are created with `mknod NAME TYPE MAJOR MINOR`, where TYPE is `c` or `b` (or `p` for a named pipe, which needs no numbers). Creating device nodes needs the `CAP_MKNOD` capability, which root has in this container. The `-m` option sets the permission bits; without it, the node gets `0666` minus the umask.

```console verify=output
$ cd "$(mktemp -d)"
$ sudo mknod -m 666 demo-null c 1 3
$ stat -c '%n: %F %Hr:%Lr %A' demo-null
demo-null: character special file 1:3 crw-rw-rw-
$ echo "this disappears" > demo-null
$ wc -c < demo-null
0
```

`demo-null` has a different name and lives somewhere else, but it *is* `/dev/null`: same type, same numbers, same driver. That's how `/dev` itself was populated by hand on early Unix systems, and how the `null(4)` manual page still describes creating it: `mknod -m 666 /dev/null c 1 3`.

> [!NOTE]
> Without `-m 666`, `sudo mknod` gives you `crw-r--r--` owned by root, and writing to it as yourself fails with **Permission denied**. That's ordinary file permissions, not the device: the inode's mode is checked before the driver is ever involved.

::exercise[make-blackhole]

## Why containers can't just mknod their way to the disk

If anyone with `CAP_MKNOD` could make a node for the host's disk, containers would be pointless. So the kernel's **device controller** (part of cgroups) adds a second check at `open` time: a process may only open device numbers its cgroup allows. Docker's default policy allows creating any node (the `m` permission) but reading and writing only a short list: the memory devices you've seen, `/dev/tty`, the console, and pseudo-terminals.

Watch what happens with a node for the VM's disk, built from the numbers in `/sys`:

```console verify=output exit=1
$ cd "$(mktemp -d)"
$ sudo mknod demo-disk b $(tr ':' ' ' < /sys/block/vda/dev)
$ stat -c '%F' demo-disk
block special file
$ sudo head -c 512 demo-disk
head: cannot open 'demo-disk' for reading: Operation not permitted
```

Even root can't open it. Learn to tell the two errors apart:

- **Permission denied** (`EACCES`): the file's owner and mode don't allow you. `chmod`, `chown` or `sudo` can fix that.
- **Operation not permitted** (`EPERM`) when opening a device: a policy above file permissions said no. Here it's the device cgroup; elsewhere it may be a missing capability.

> [!LIMITATION]
> Because of the device cgroup, this course can't let you read raw disks, `/dev/mem` or input devices. On your own Linux machine, try `ls -l /dev/sda* /dev/nvme*` and `ls -l /dev/input` to see real block and input devices, and `tty` to find your terminal's `/dev/pts/N` (character major 136).

## What you learned

- A device file stores a type (`c` or `b`) and a major:minor number; opening it connects you to a kernel driver.
- The major picks the driver and the minor picks the device; `/proc/devices` lists the majors, and `devices.txt` is the official registry.
- `/dev/null`, `/dev/zero`, `/dev/full`, `/dev/random`, `/dev/urandom` and `/dev/tty` are character devices of the memory and tty drivers.
- `mknod -m MODE NAME TYPE MAJOR MINOR` creates nodes, but the device cgroup decides which ones a container may open.
