# Making and checking filesystems

A partition is just a range of empty sectors. Before it can store files, it needs a **filesystem**: the on-disk structures that record which blocks are free, which file owns which blocks, and how names map to files. Writing those structures is the job of `mkfs`. In this lesson you'll create ext4, XFS and FAT filesystems, read their identity with `blkid` and `dumpe2fs`, deliberately damage one and repair it with `e2fsck`, and prepare a swap area with `mkswap`.

> [!LIMITATION]
> As in the previous lesson, you'll work on image files in `~/lessons/mkfs`, because there are no loop devices to turn them into disks. Every tool here accepts a file in place of a device and writes exactly the same bytes. You can't mount the results; the next lesson mounts other kinds of filesystem instead.

## mkfs and its family

`mkfs` is a front end: `mkfs -t ext4 target` runs `mkfs.ext4 target`. Each filesystem type has its own program with its own options, and on Ubuntu they live in `/usr/sbin`:

| Program | Filesystem | Package |
|---|---|---|
| `mkfs.ext4` (also `mkfs.ext2`, `mkfs.ext3`, all links to `mke2fs`) | ext2/3/4 | e2fsprogs |
| `mkfs.xfs` | XFS | xfsprogs |
| `mkfs.vfat` (a link to `mkfs.fat`) | FAT12/16/32 | dosfstools |
| `mkswap` | swap area | util-linux |

> [!WARNING]
> `mkfs` overwrites the start of the target without asking whether it holds data you care about. On a real system, check the device name with `lsblk -f` first: formatting `/dev/sdb1` when you meant `/dev/sdc1` is a classic way to lose a disk.

## Creating an ext4 filesystem

`mkfs.ext4` works on an existing file, or creates one if you give a size after the name:

```console verify=output
$ cd ~/lessons/mkfs
$ mkfs.ext4 -q -L notes -U 0b1d5c2e-1f2a-4c3a-9e2f-0a1b2c3d4e5f notes.img 64M
Creating regular file notes.img
$ blkid notes.img
notes.img: LABEL="notes" UUID="0b1d5c2e-1f2a-4c3a-9e2f-0a1b2c3d4e5f" BLOCK_SIZE="4096" TYPE="ext4"
```

The options you'll use most:

| Option | Meaning |
|---|---|
| `-L label` | A **label** of up to 16 characters, a name you choose. |
| `-U uuid` | A specific **UUID**. Normally you leave it out and get a random one; here it's fixed so the output above stays the same. |
| `-q` | Quiet: skip the progress report. |
| `-b size` | Block size: 1024, 2048 or 4096 bytes. |
| `-m percent` | Blocks reserved for root, 5% by default. Data-only disks often use `-m 0` or `-m 1`. |
| `-i bytes` / `-N count` | Bytes of space per inode, or an exact inode count. More inodes suit many small files. |
| `-n` | Dry run: show what would be created, without writing. |
| `-d dir` | Copy a directory's contents into the new filesystem. |

Without `-b`, `-i` and friends, `mke2fs` picks values from `/etc/mke2fs.conf` based on the size: tiny filesystems get different defaults from large ones.

### Labels, UUIDs and blkid

Every filesystem carries two identities in its superblock: a **UUID**, a 128-bit number that's practically unique, and an optional **label**. They let the system find a filesystem by *what it is*, wherever the disk happens to be attached. You'll put them to work in `/etc/fstab` in the next lesson.

`blkid` reads those identities by probing the device's signatures. `-p` makes it probe the device itself instead of trusting its cache, and `-s` and `-o value` pick out one field:

```bash
blkid -p notes.img
blkid -s UUID -o value notes.img
```

To change them later, use the filesystem's own tools: `e2label` or `tune2fs -L` for ext4 labels, `tune2fs -U random` for a new UUID, `xfs_admin -L` for XFS and `fatlabel` for FAT.

### Reading the superblock: dumpe2fs

The **superblock** is the filesystem's master record: its size, block size, inode count, features, state and identity. `dumpe2fs -h` prints it; without `-h` it also lists every block group, which you'll explore in the *Filesystem internals* lesson. `tune2fs -l` shows the same header.

```console verify=output
$ dumpe2fs -h ~/lessons/mkfs/notes.img 2>/dev/null | grep -E '^(Filesystem volume name|Block count|Reserved block count|Block size|Inode count):'
Filesystem volume name:   notes
Inode count:              16384
Block count:              16384
Reserved block count:     819
Block size:               4096
```

`2>/dev/null` hides the version banner that `dumpe2fs` prints on standard error. The reserved count is 5% of 16,384 blocks.

::exercise[labelled-ext4]

## Checking a filesystem: e2fsck

A crash, a failing disk or a bug can leave a filesystem's structures inconsistent: a block marked free that a file still uses, a directory entry pointing at a deleted inode, a wrong free-space count. `fsck` (*filesystem check*) finds and repairs such damage. Like `mkfs`, it's a front end: for ext4 it runs `e2fsck`, also called `fsck.ext4`.

| Option | Meaning |
|---|---|
| `-n` | Open read-only and answer *no* to every question: check without changing anything. |
| `-f` | Force a full check even if the filesystem is marked clean. Without it, a clean filesystem is skipped. |
| `-y` | Answer *yes* to every question: repair everything it can. |
| `-p` | *Preen*: fix safe problems automatically and stop on anything serious. Boot scripts use this. |
| `-b block` | Use a backup superblock at this block number. |

```console verify=output
$ e2fsck -fn ~/lessons/mkfs/notes.img
e2fsck 1.47.0 (5-Feb-2023)
Pass 1: Checking inodes, blocks, and sizes
Pass 2: Checking directory structure
Pass 3: Checking directory connectivity
Pass 4: Checking reference counts
Pass 5: Checking group summary information
notes: 11/16384 files (9.1% non-contiguous), 2065/16384 blocks
```

The five passes check inodes and their blocks, directories, that every directory is reachable from the root, link counts, and finally the free block and inode counts. The last line summarises usage: 11 inodes in use (the root directory, `lost+found` and reserved inodes) and 2,065 blocks, mostly the journal and inode tables.

The **exit status** reports what happened, as a sum of these values:

| Status | Meaning |
|---|---|
| 0 | No errors |
| 1 | Errors were found and corrected |
| 2 | Errors were corrected; the system should be rebooted |
| 4 | Errors were left uncorrected |
| 8 | Operational error |

> [!WARNING]
> Never repair a mounted filesystem. The kernel keeps its own copy of the metadata in memory and will overwrite `e2fsck`'s repairs, or be corrupted by them. Unmount it first, or check the root filesystem at boot.

### Damage and repair

Every ext4 filesystem with more than one block group keeps **backup copies** of the superblock in some of its groups. If the primary is destroyed, `e2fsck` can rebuild it from a backup. Here's a real repair, start to finish. `-b 1024` makes the filesystem use 1 KiB blocks, so that 64 MiB is split into eight block groups of 8 MiB, and `dumpe2fs` shows where the backups are:

```console verify=output
$ cd ~/lessons/mkfs
$ mkfs.ext4 -q -b 1024 -L vault vault.img 64M
Creating regular file vault.img
$ dumpe2fs vault.img 2>/dev/null | grep -i 'superblock at'
  Primary superblock at 1, Group descriptors at 2-2
  Backup superblock at 8193, Group descriptors at 8194-8194
  Backup superblock at 24577, Group descriptors at 24578-24578
  Backup superblock at 40961, Group descriptors at 40962-40962
  Backup superblock at 57345, Group descriptors at 57346-57346
$ dd if=/dev/zero of=vault.img bs=1024 seek=1 count=1 conv=notrunc status=none
$ dumpe2fs -h vault.img 2>&1 | tail -n 2
dumpe2fs: Bad magic number in super-block while trying to open vault.img
Couldn't find valid filesystem superblock.
$ e2fsck -fy -b 8193 -B 1024 vault.img > /dev/null 2>&1; echo "exit status $?"
exit status 1
$ e2fsck -fn vault.img 2>/dev/null | tail -n 1
vault: 11/16384 files (0.0% non-contiguous), 9513/65536 blocks
$ rm vault.img
```

Step by step:

1. The `dd` command overwrites 1 KiB at offset 1024 (`bs=1024 seek=1 count=1`) with zeros: exactly the primary superblock. `conv=notrunc` stops `dd` from cutting the file short after writing.
2. `dumpe2fs` can no longer find the *magic number* `0xEF53` that marks an ext superblock, so it gives up.
3. `e2fsck -b 8193 -B 1024` reads the backup superblock at block 8193 (`-B` gives the block size, needed to find it), checks everything, and writes a fresh primary. Exit status 1 means *errors corrected*.
4. A second, read-only check with `-fn` now finds nothing wrong.

If you don't know where the backups are, `mke2fs -n` with the same size and options prints their locations without writing anything. And `e2fsck` tries the backups by itself when the primary is unreadable: it prints *Superblock invalid, trying backup blocks...*.

> [!NOTE]
> A 64 MiB filesystem with the default 4 KiB blocks has only **one** block group, because one group covers 32,768 blocks, 128 MiB. It has no backup superblock at all. That's why the demo uses 1 KiB blocks.

::exercise[repair-image]

## XFS and FAT in brief

**XFS** is a journaling filesystem designed for large files and parallel I/O, divided into independent *allocation groups*. `mkfs.xfs` refuses anything smaller than 300 MB:

```console verify=output
$ cd ~/lessons/mkfs
$ truncate -s 300M xfs.img
$ mkfs.xfs -q -L logs xfs.img
$ xfs_admin -l xfs.img
label = "logs"
$ rm xfs.img
```

XFS labels are at most 12 characters. Its checker is `xfs_repair` (`-n` checks without changing anything, and `-f` tells it the target is a file); `fsck.xfs` exists only so that boot scripts have something to call, and does nothing. An XFS filesystem is grown while mounted with `xfs_growfs`; shrinking it is barely supported, so size XFS generously from the start.

**FAT** (`vfat`) is the lowest common denominator that every operating system and most firmware can read: USB sticks, SD cards and the EFI System Partition use it. `mkfs.vfat -n LABEL target` creates one; labels are up to 11 characters and are conventionally upper case. FAT has no Unix owners or permissions, and its UUID is just a short volume serial number such as `853E-892D`. `fsck.vfat -n` checks it.

## Swap space: mkswap

**Swap** is disk space the kernel uses to hold memory pages it has evicted from RAM. It can be a partition or a file, and `mkswap` prepares either by writing a small header with a signature, a UUID and an optional label. A swap file must have no holes, because the kernel writes to its blocks directly without going through the filesystem, so create it with `dd` rather than `truncate`:

```bash
dd if=/dev/zero of=swapfile bs=1M count=32 status=none
chmod 600 swapfile
sudo chown root:root swapfile
mkswap -L spare swapfile
```

`mkswap` warns if the file has holes or if anyone but the owner can read it: swap can contain any process's memory, passwords included. Then, on a normal system, `sudo swapon swapfile` starts using it, `swapon --show` lists active swap areas, and an `/etc/fstab` line such as `/swapfile none swap sw 0 0` enables it at boot.

> [!LIMITATION]
> `swapon` needs privileges the container doesn't have, so you can prepare swap here but not activate it. `swapon --show` and `/proc/swaps` still show something: the swap file of Docker Desktop's Linux VM, because swap belongs to the kernel, which your container shares.

::exercise[swap-file]

## What you learned

- `mkfs -t TYPE` calls `mkfs.TYPE`; `mkfs.ext4` takes a label (`-L`), UUID (`-U`), block size (`-b`), reserved percentage (`-m`) and inode settings.
- `blkid` reads a filesystem's type, label and UUID; `dumpe2fs -h` and `tune2fs -l` show an ext4 superblock.
- `e2fsck -fn` checks without changing anything, `-fy` repairs, and `-b` uses a backup superblock; the exit status says what happened. Never repair a mounted filesystem.
- XFS needs at least 300 MB and uses `xfs_repair`; FAT is for portability; `mkswap` prepares a hole-free, private file or partition as swap.
