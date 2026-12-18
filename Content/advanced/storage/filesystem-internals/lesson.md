# Filesystem internals

You've made filesystems and repaired one. Now open one up. In this lesson you'll look inside ext4, the default Linux filesystem, and see how it's organised: the superblock and its backups, block groups, inodes and the extents that point to a file's data, the journal that keeps it consistent after a crash, and the extended attributes that hang extra information on a file. Your tools are `dumpe2fs` and `debugfs`, which read an ext4 image directly, no mounting required.

Each example builds a small image in `~/lessons/filesystem-internals`. `mkfs.ext4 -d DIR` copies a directory into the new filesystem as it's created, which is how you'll get files into an image you can't mount.

## Blocks and block groups

ext4 divides its space into **blocks** of 1, 2 or 4 KiB, and groups consecutive blocks into **block groups**. Each group tracks its own free blocks with a **block bitmap** that fits in exactly one block, one bit per block. So a group holds 8 × block-size blocks: 8,192 blocks with 1 KiB blocks, and 32,768 blocks, 128 MiB, with 4 KiB blocks.

```console verify=output
$ cd ~/lessons/filesystem-internals
$ rm -rf lab.img src && mkdir -p src/docs
$ seq 1 100000 > src/docs/numbers.txt
$ echo hello > src/hello.txt
$ mkfs.ext4 -q -b 1024 -L lab -d src lab.img 32M
Creating regular file lab.img
$ dumpe2fs -h lab.img 2>/dev/null | grep -E '^(Block count|Blocks per group|Inodes per group|Inode size|First inode|Journal inode):'
Block count:              32768
Blocks per group:         8192
Inodes per group:         2048
First inode:              11
Inode size:	          256
Journal inode:            8
```

32,768 blocks of 1 KiB make four groups of 8,192. Without `-h`, `dumpe2fs` describes each group; `sed -n` picks out group 0, and the second `sed` drops the checksums, which differ for every filesystem:

```console verify=output
$ cd ~/lessons/filesystem-internals
$ dumpe2fs lab.img 2>/dev/null | sed -n '/^Group 0:/,/^Group 1:/p' | sed 's/,* *csum 0x[0-9a-f]*//'
Group 0: (Blocks 1-8192)
  Primary superblock at 1, Group descriptors at 2-2
  Reserved GDT blocks at 3-257
  Block bitmap at 258 (+257)
  Inode bitmap at 262 (+261)
  Inode table at 266-777 (+265)
  5287 free blocks, 2034 free inodes, 3 directories, 2034 unused inodes
  Free blocks: 2906-8192
  Free inodes: 15-2048
Group 1: (Blocks 8193-16384) [INODE_UNINIT, BLOCK_UNINIT]
```

Reading group 0 from the top:

- The **superblock**, then the **group descriptors**: one small record per group saying where its bitmaps and inode table are and how much is free.
- **Reserved GDT blocks**: room for more group descriptors, so the filesystem can be grown later.
- The **block bitmap** and **inode bitmap**: one bit per block and per inode, set when it's in use.
- The **inode table**: 2,048 inodes of 256 bytes, 512 blocks.
- Everything after that is data.

The bitmaps sit a few blocks apart because of **flex_bg**: ext4 stores the bitmaps and inode tables of several groups (16 by default) together at the start of the first one, so metadata is close together and large files can run through the other groups without interruption. Group 1's bitmaps and inode table therefore live in group 0. Its flags, `INODE_UNINIT, BLOCK_UNINIT`, say something else: its inode bitmap and block bitmap haven't been initialised yet, because nothing has been stored in the group so far.

## The superblock and its backups

The **superblock** is the filesystem's master record: block and inode counts, block size, features, the UUID and label, the state (clean or not) and mount statistics. It always starts 1,024 bytes into the filesystem; with 1 KiB blocks that's block 1, which is why group 0 starts at block 1 here. It's identified by the magic number `0xEF53`, the same for ext2, ext3 and ext4.

Losing it would mean losing the map to everything, so ext4 keeps **backup copies**, each followed by a copy of the group descriptors. With the `sparse_super` feature, on by default, backups go only in group 1 and in groups whose number is a power of 3, 5 or 7: groups 1, 3, 5, 7, 9, 25, 27, 49 and so on. That keeps a few copies spread across the disk without wasting space in every group.

```console verify=output
$ cd ~/lessons/filesystem-internals
$ dumpe2fs lab.img 2>/dev/null | grep -i 'superblock at'
  Primary superblock at 1, Group descriptors at 2-2
  Backup superblock at 8193, Group descriptors at 8194-8194
  Backup superblock at 24577, Group descriptors at 24578-24578
```

Four groups, numbered 0 to 3: the primary is in group 0 and backups are in groups 1 and 3. A backup is the first block of its group, so with 1 KiB blocks the first backup is at 8,193; with 4 KiB blocks it's at 32,768. Those are the numbers you give to `e2fsck -b`.

::exercise[backup-superblock]

## Inodes

An **inode** describes one file: its type and permissions, owner and group, size, timestamps, link count, and where its data is. What it doesn't hold is the file's **name**. Names live in directories, which are lists of *name → inode number* pairs. That's how hard links work: two names in directories, one inode, and the link count says how many names point to it.

Inodes are numbered from 1, and the first few are reserved: inode 2 is always the root directory and inode 8 the journal. *First inode: 11* in the superblock says that ordinary files start at 11, and `mke2fs` gives that one to `lost+found`. `ls -i` shows inode numbers on any filesystem:

```console verify=output
$ cd ~/lessons/filesystem-internals
$ echo draft > a.txt
$ ln a.txt b.txt
$ stat -c '%n: inode %i, %h links' a.txt b.txt | sed 's/inode [0-9]*/inode N/'
a.txt: inode N, 2 links
b.txt: inode N, 2 links
$ [ a.txt -ef b.txt ] && echo 'same inode'
same inode
$ rm a.txt b.txt
```

(The `sed` hides the actual number, which depends on what else is on the disk; it's the same for both names.)

`debugfs` is ext4's filesystem debugger. `-R` runs one request and exits; without it you get an interactive `debugfs:` prompt. It opens images read-only unless you add `-w`. Paths are inside the image:

```console verify=output
$ cd ~/lessons/filesystem-internals
$ debugfs -R 'ls -p /' lab.img 2>/dev/null | cut -d/ -f2,6
2/.
2/..
11/lost+found
12/docs
14/hello.txt
$ debugfs -R 'imap /docs/numbers.txt' lab.img 2>/dev/null
Inode 13 is part of block group 0
	located at block 269, offset 0x0000
```

`ls -p` prints each entry as slash-separated fields, of which `cut` keeps the inode number and the name. `imap` finds where an inode is stored: group 0's inode table starts at block 266, and four 256-byte inodes fit in a 1 KiB block, so inode 13 is the first one in the table's fourth block, 269.

`debugfs -R 'stat /docs/numbers.txt' lab.img` shows the whole inode: mode, owner, size, timestamps (including `crtime`, the creation time, which ext4 stores but `ls` doesn't show), and the extents.

::exercise[find-the-inode]

## Extents

Old filesystems listed every data block of a file, one pointer each. ext4 uses **extents** instead: each one says "logical blocks *a* to *b* of the file are physical blocks *x* to *y* on disk". One extent covers up to 32,768 blocks, which is 128 MiB with 4 KiB blocks, so a large, unfragmented file needs only a handful. The inode itself has room for four extents; a file with more gets an **extent tree**, with index blocks pointing to blocks full of extents.

```console verify=output
$ cd ~/lessons/filesystem-internals
$ debugfs -R 'ex /docs/numbers.txt' lab.img 2>/dev/null
Level Entries       Logical      Physical Length Flags
 0/ 0   1/  1     0 -   575  2329 -  2904    576 
```

`numbers.txt` is 588,895 bytes, so it needs 576 blocks of 1 KiB, and they're contiguous: one extent at level 0, stored in the inode. `debugfs -R 'blocks /docs/numbers.txt' lab.img` lists every block number instead. On a mounted filesystem, `filefrag -v FILE` shows the same thing for a real file, for example one in your home directory, which is ext4. For a file written moments ago, run `sync` first: until the data is flushed, its extents are only reserved (`delalloc`) and have no location yet. A file with many extents is **fragmented**, and reading it means more seeking.

## The journal

Creating a file changes several structures: a bitmap, an inode, a directory, the group's free counts. If the power fails halfway, they disagree, and before journaling, only a full `fsck` of the whole disk could sort that out.

ext4's **journal** is a log, stored in inode 8. Before changing the main filesystem, ext4 writes a description of the change to the journal as a *transaction*, then marks it committed. After a crash, mounting the filesystem **replays** committed transactions and throws away incomplete ones, which takes seconds instead of a full check. The `has_journal` feature in `dumpe2fs -h` shows that a filesystem has one, and `debugfs -R logdump IMAGE` prints its contents.

The mount option `data=` chooses how file *contents* relate to the journal:

| Mode | What happens |
|---|---|
| `data=ordered` | The default. Only metadata goes through the journal, but a file's data blocks are written before the metadata that refers to them is committed. After a crash, files don't contain stale garbage. |
| `data=writeback` | Only metadata is journaled, with no ordering. Can be faster, but after a crash, recently written files can contain old data. |
| `data=journal` | Data and metadata both go through the journal: everything is written twice. It disables delayed allocation, and the kernel documentation marks it deprecated, with removal planned for 2028. |

The journal protects the filesystem's **structure**, not your data: a file being written at the moment of the crash can still lose its last few seconds of changes. That's what `fsync` and backups are for.

## Extended attributes

**Extended attributes** (xattrs) are name–value pairs attached to a file, alongside its ordinary metadata. Names have a **namespace** prefix that decides who may use them:

| Namespace | Who can use it | Used for |
|---|---|---|
| `user.` | Anyone allowed to read the file (to see them) or write it (to change them); regular files and directories only | Anything applications like: a checksum, a source URL, a tag |
| `trusted.` | Only processes with `CAP_SYS_ADMIN` | Information hidden from users, used by overlayfs and others |
| `security.` | The kernel and security modules | File capabilities, SELinux and AppArmor labels |
| `system.` | The kernel | POSIX ACLs |

`setfattr` sets and removes them, and `getfattr` reads them. They come from the `attr` package.

```console verify=output
$ cd ~/lessons/filesystem-internals
$ echo 'Q3 figures' > report.txt
$ setfattr -n user.reviewer -v ana report.txt
$ getfattr -d report.txt
# file: report.txt
user.reviewer="ana"

$ getfattr -n user.reviewer --only-values report.txt; echo
ana
$ setfattr -x user.reviewer report.txt
$ getfattr -d report.txt
$ rm report.txt
```

- `setfattr -n NAME -v VALUE` sets an attribute, and `setfattr -x NAME` removes it.
- `getfattr -d` dumps the attributes whose names match `-m PATTERN`; the default pattern shows only `user.` attributes, and `-m -` shows them all.
- `getfattr -n NAME --only-values` prints just the value, with no newline after it.

You've already met xattrs without knowing it. `ping` can send raw packets without being set-user-ID because of a **file capability**, stored as `security.capability`, and an ACL set with `setfacl` is stored as `system.posix_acl_access`:

```console verify=output
$ getfattr -d -m - /usr/bin/ping 2>/dev/null
# file: usr/bin/ping
security.capability=0sAQAAAgAgAAAAAAAAAAAAAAAAAAA=

$ getcap /usr/bin/ping
/usr/bin/ping cap_net_raw=ep
```

The `0s` prefix means the value is shown in Base64, because it's binary. `getcap` decodes it.

On ext4, small xattrs are stored inside the inode, in the space left over in each 256-byte inode; larger ones go to a separate block. They're easy to lose when copying: plain `cp` drops them, `cp -a` or `cp --preserve=xattr` keeps them, `rsync` needs `-X`, and `tar` needs `--xattrs`. In an image you can't mount, `debugfs -R 'ea_list PATH'` lists them.

> [!LIMITATION]
> `trusted.` attributes need `CAP_SYS_ADMIN`, which the standard container doesn't have, so `setfattr -n trusted.…` fails with *Operation not permitted*, even with `sudo`.

::exercise[tag-with-xattr]

## What you learned

- ext4 splits its blocks into block groups of 8 × block-size blocks, each with a block bitmap, an inode bitmap and an inode table; flex_bg packs those together.
- The superblock starts at byte 1024, with backups at the start of groups 1 and powers of 3, 5 and 7; `dumpe2fs` lists them, for `e2fsck -b`.
- An inode holds a file's metadata and extents but not its name; directories map names to inode numbers, and `debugfs` shows inodes, extents and blocks inside an image.
- The journal replays committed transactions after a crash; `data=ordered` is the default mode.
- Extended attributes live in namespaces (`user.`, `trusted.`, `security.`, `system.`), are managed with `setfattr` and `getfattr`, and hold file capabilities and ACLs.
