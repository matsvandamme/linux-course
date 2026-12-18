# Disks and filesystems at a glance

Every file you open lives somewhere physical: on a disk, in a partition, inside a filesystem, attached to the directory tree at a mount point. When a disk fills up, a mount goes missing or a server won't boot, you need to know which of those layers is involved. This lesson gives you the map and the three tools that read it: `lsblk`, `df` and `findmnt`.

## The storage stack

Linux builds storage up in layers. Reading from the bottom:

```text
block device      /dev/sda            a whole disk, read and written in fixed-size blocks
partition table   GPT or MBR          a small index at the start of the disk
partition         /dev/sda2           a slice of the disk described by that table
filesystem        ext4, xfs, vfat     a structure inside the partition that stores files
mount point       /home               the directory where that filesystem is attached
path              /home/ana/notes.txt what programs actually open
```

A **block device** is the kernel's view of something that stores data in blocks: a real disk, a virtual disk in a VM, a USB stick, a RAM disk, or a *loop device* that makes an ordinary file look like a disk. The **partition table** divides the device into **partitions**, and each partition usually holds one **filesystem**. A filesystem is invisible until it's **mounted**: attached to a directory, its mount point. From then on, every path below that directory is served by that filesystem.

Some filesystems have no device at all. `proc`, `sysfs` and `tmpfs` are created by the kernel in memory, and you'll meet several of them below.

## Block devices: lsblk

`lsblk` lists block devices as a tree, with partitions under their disk. It reads the kernel's device list from `/sys`. In a normal installation, you'd see something like this:

```text
NAME   MAJ:MIN RM   SIZE RO TYPE MOUNTPOINTS
sda      8:0    0 238.5G  0 disk
├─sda1   8:1    0     1G  0 part /boot/efi
└─sda2   8:2    0 237.4G  0 part /
```

| Column | Meaning |
|---|---|
| `NAME` | The device name; its file is `/dev/NAME`. |
| `MAJ:MIN` | The major and minor device numbers. The major number says which driver handles the device (8 is SCSI/SATA disks). |
| `RM` | 1 if the device is removable. |
| `SIZE` | The size, in powers of 1024. |
| `RO` | 1 if the device is read-only. |
| `TYPE` | `disk`, `part` (partition), `loop`, `rom` and so on. |
| `MOUNTPOINTS` | Where filesystems from this device are mounted. |

Run it in your terminal:

```bash
lsblk
```

Your container shares the kernel of Docker Desktop's Linux VM, so `lsblk` shows *the VM's* devices:

- `vda` is the VM's virtual disk (a virtio disk, hence the `v`), with one partition, `vda1`. Its mount points are your home directory and three single files Docker places in `/etc`.
- `vdb` is a small read-only disk that belongs to the VM itself.
- `nbd0` to `nbd15` are *network block devices* the VM's kernel offers. They show `0B` because nothing is connected to them. `lsblk -e 1,43` hides them: `-e` excludes devices by major number, and 43 is `nbd`. Why the 1? By default `lsblk` already hides RAM disks, major 1, but a `-e` list replaces that default, so without the 1 you'd suddenly see `ram0` to `ram15`.

`lsblk -f` adds the filesystem type, label and UUID of each device. Here those columns stay empty: the container has no device files for the VM's disks (look in `/dev`: there's no `vda`), so nothing can open them to read their signatures.

> [!LIMITATION]
> Your container can't open the VM's disks, and it has no loop device files (the VM's kernel has a few, which `lsblk -a` reveals, but the container can't use them), so you can't attach a disk image as a device here. In this module you'll work on **image files** instead: tools like `sfdisk`, `mkfs` and `e2fsck` accept a file wherever they accept a device, so you can partition, format, inspect and repair images exactly as you would a real disk. You just can't mount them.

## Filesystems in use: df

`df` (*disk free*) works the other way round. It starts from mounted filesystems and asks each one how full it is. `-h` prints human-readable sizes, and `-T` adds the filesystem type:

```bash
df -hT
```

Each line is one mounted filesystem: its source, type, size, used and available space, how full it is as a percentage, and where it's mounted. You can also ask about specific paths, and `--output` picks the columns:

```console verify=output
$ df --output=fstype,target ~ /
Type    Mounted on
ext4    /home/learner
overlay /
```

Two things to know when reading `df`:

- Without arguments, `df` lists each device only once. Your home directory and `/etc/hosts` both come from `/dev/vda1`, so a plain `df` shows that device just once, under whichever mount it found first. Name a path, as above, to see the mount that serves it.
- *Used* plus *Available* is usually less than *Size*. ext4 keeps 5% of its blocks in reserve for root by default, so the system can still write logs when ordinary users have filled the disk.

### Running out of inodes

Every file and directory needs an **inode**, the record that holds its owner, permissions, size and the location of its data. Many filesystems, including ext4, create a fixed number of inodes when the filesystem is made. Millions of tiny files can use them all up while plenty of space remains, and then creating a file fails with *No space left on device* even though `df -h` shows free space. `df -i` shows the inode counts instead of blocks:

```bash
df -i ~
```

When a disk looks "full" but `df -h` disagrees, check `df -i` next.

## The mount table: findmnt

`findmnt` shows every mounted filesystem as a tree, which makes the nesting clear. It reads the kernel's mount table, the same information as `/proc/self/mountinfo`:

```bash
findmnt
```

Here's what you'll see in this container, top to bottom:

| Mount point | Type | What it is |
|---|---|---|
| `/` | `overlay` | The container's root. *overlayfs* stacks the image's read-only layers (`lowerdir=…`) under one writable layer (`upperdir=…`). Files you change are copied up into the writable layer; the image itself never changes. |
| `/proc` | `proc` | The kernel's process and system information, generated on demand. Some parts, such as `/proc/sys`, are remounted read-only, and a few files are hidden by mounting an empty `tmpfs` file over them (shown as `tmpfs[/null]`). |
| `/dev` | `tmpfs` | A small in-memory directory holding the few device files a container gets. Below it: `devpts` for terminals, `mqueue` for POSIX message queues, and `/dev/shm`, a `tmpfs` for shared memory. |
| `/sys` | `sysfs` | The kernel's device and driver tree, read-only here. Below it, `/sys/fs/cgroup` is the `cgroup2` filesystem that limits the container's resources. |
| `/etc/hostname`, `/etc/hosts`, `/etc/resolv.conf` | `ext4` | Single files that Docker writes on the VM's disk and *bind-mounts* into the container. The part in brackets, `/dev/vda1[/docker/containers/…]`, is the directory inside that filesystem that was mounted. |
| `/home/learner` | `ext4` | A Docker volume on the VM's disk, so your home directory survives when the container is rebuilt. |

`findmnt` has a few options you'll use constantly:

- `findmnt PATH` shows the mount *at* exactly that mount point.
- `-T PATH` (`--target`) finds the mount that *contains* any path, mount point or not.
- `-n` drops the header, and `-o` picks the columns, such as `TARGET`, `SOURCE`, `FSTYPE`, `OPTIONS`.
- `-t TYPE` lists only filesystems of one type, for example `findmnt -t tmpfs`.

```console verify=output
$ findmnt -n -o TARGET,FSTYPE -T ~/lessons
/home/learner ext4
$ findmnt -n -o FSTYPE,OPTIONS /proc
proc   rw,nosuid,nodev,noexec,relatime
```

The **options** column says how a filesystem is mounted: `rw` or `ro`, and restrictions like `nosuid`, `nodev` and `noexec`, which you'll study in the *Mounting and fstab* lesson.

`stat -f` asks a path's filesystem directly, which can surprise you:

```console verify=output
$ stat -f -c %T / ~ /proc
overlayfs
ext2/ext3
proc
```

ext4 really is ext4: ext2, ext3 and ext4 share one magic number in the superblock, and `stat` names it after the oldest of the family.

::exercise[root-and-home]

## Which tool when?

| Question | Tool |
|---|---|
| Which disks and partitions does this machine have, and how big are they? | `lsblk` |
| Which filesystem is on a device, and what are its label and UUID? | `lsblk -f`, `blkid` |
| How full is each filesystem? Are inodes running out? | `df -h`, `df -i` |
| What is mounted where, with which options? | `findmnt` |
| Which filesystem serves this path? | `findmnt -T path`, `df path` |

A common mistake is to look for a mount in `lsblk` alone. `lsblk` only knows about block devices, so it never shows `tmpfs`, `proc` or overlay mounts. `findmnt` shows them all.

::exercise[which-mount]

## What you learned

- Storage is a stack: block device, partition table, partition, filesystem, mount point, path.
- `lsblk` lists block devices from `/sys`, `df` reports space and inode use per mounted filesystem, and `findmnt` shows the whole mount tree with options.
- `findmnt -T path` and `df path` find the filesystem that serves a path.
- A filesystem can be "full" because it ran out of inodes: check `df -i`.
- This container's root is overlayfs, your home is a Docker volume on the VM's ext4 disk, and `/proc`, `/sys` and `/dev` are kernel filesystems.
