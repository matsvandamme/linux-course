# Links and inodes

A file's name and the file itself are two different things. Once you see how Linux separates them, a lot of puzzles go away: why renaming is instant, why deleting a file doesn't always free its space, and how one file can live in two folders at once.

## Names point to inodes

Every file on a Linux filesystem has an **inode** (*index node*): a small record that holds everything about the file *except its name*. That includes its type, permissions, owner, size, timestamps, where its data sits on the disk, and a **link count**. Each inode has a number that is unique within its filesystem.

A directory is, underneath, just a list of entries that pair a **name** with an **inode number**. When you open `notes.txt`, the kernel looks the name up in the directory, finds the inode number, and from there finds the data.

`ls -i` adds the inode number in front of each name:

```bash
ls -li ~/lessons/links
```

The first column is the inode number, and the number after the permissions is the link count: how many names point at that inode. The numbers you see depend on your filesystem, so yours will differ from anyone else's.

> [!NOTE]
> Renaming a file with `mv` inside one filesystem only rewrites a directory entry. The inode and the data don't move, which is why renaming a huge file is instant.

## Hard links: a second name

A **hard link** is simply another directory entry pointing to the same inode. `ln existing newname` creates one. In the example below, `echo text > file` writes a line into a file and `>>` adds one to the end; you'll meet these redirections properly in a later module. `cd "$(mktemp -d)"` first moves you into a fresh, empty scratch directory under `/tmp`, so you can experiment without touching your lesson files.

```console verify=output
$ cd "$(mktemp -d)"
$ echo "Dear diary" > original.txt
$ ln original.txt twin.txt
$ stat -c '%h %n' original.txt twin.txt
2 original.txt
2 twin.txt
$ find . -samefile original.txt | sort
./original.txt
./twin.txt
$ echo "Written through the twin" >> twin.txt
$ cat original.txt
Dear diary
Written through the twin
$ rm original.txt
$ cat twin.txt
Dear diary
Written through the twin
$ stat -c '%h %n' twin.txt
1 twin.txt
```

Here's what happened:

- `stat -c '%h %n'` printed each name's link count (`%h`) and name (`%n`). Both names report **2**, because two names share one inode.
- `find . -samefile original.txt` lists every name for the same inode. (`find` gets a lesson of its own next.)
- Text written through `twin.txt` shows up in `original.txt`. There is only one file; neither name is the "real" one.
- `rm` removes a **name**, not a file. The kernel only frees the inode and its data when the link count drops to 0 and no program has the file open.

> [!WARNING]
> A hard link is not a backup. Both names lead to the same data, so editing or truncating the file through one name changes it for the other. To keep a separate copy, use `cp`.

::exercise[second-name]

### What hard links can't do

Hard links have two limits:

- **No hard links to directories.** `ln /etc my-etc` fails with `hard link not allowed for directory`. Allowing them could create loops in the tree that would trap programs walking it.
- **No hard links across filesystems.** An inode number only means something inside its own filesystem, so a directory on one filesystem can't refer to an inode on another.

You can see the second limit in this course's environment. Your home directory is stored on its own filesystem (a Docker volume), separate from the one that holds `/` and `/tmp`. `df --output=target` shows which mount point each path belongs to:

```console verify=output exit=1
$ df --output=target ~ /tmp
Mounted on
/home/learner
/
$ cd "$(mktemp -d)"
$ touch here.txt
$ ln here.txt ~/here.txt
ln: failed to create hard link '/home/learner/here.txt' => 'here.txt': Invalid cross-device link
```

### Directories and their link counts

Directories have link counts too, and now you can explain them. A new directory has 2: its own name in its parent, and the `.` entry inside it. Each subdirectory adds one more, because its `..` entry points back up.

```console verify=output
$ cd "$(mktemp -d)"
$ mkdir -p box/one box/two
$ stat -c '%h %n' box box/one
4 box
2 box/one
```

## Symbolic links: a signpost

A **symbolic link** (symlink, or soft link) is a small file of its own type whose content is just a **path**. When a program opens the symlink, the kernel follows the path and opens whatever is there. `ln -s target linkname` creates one. The `-s` stands for *symbolic*.

```console verify=output
$ cd "$(mktemp -d)"
$ echo "colour = blue" > settings-v2.conf
$ ln -s settings-v2.conf settings.conf
$ stat -c '%F' settings.conf
symbolic link
$ readlink settings.conf
settings-v2.conf
$ cat settings.conf
colour = blue
```

In `ls -l`, a symlink starts with `l` and shows where it points: `settings.conf -> settings-v2.conf`. `readlink` prints the stored path, exactly as it was written. Because a symlink only stores a path, it doesn't have the limits of a hard link:

| | Hard link | Symbolic link |
|---|---|---|
| What it is | Another name for the same inode | A separate small file holding a path |
| Works for directories | No | Yes |
| Works across filesystems | No | Yes |
| If the original name is deleted | Still works: the data stays | Breaks: it points at nothing |
| `ls -l` shows | `-` and a link count above 1 | `l` and `name -> target` |

You've already used symlinks without knowing it. On Ubuntu 24.04, `/bin` is a symlink to `usr/bin`, so every program in "`/bin`" really lives in `/usr/bin`. `readlink -f` follows every link in a path, all the way, and prints the final, absolute location:

```console verify=output
$ readlink /bin
usr/bin
$ readlink -f /bin/ls
/usr/bin/ls
```

> [!WARNING]
> To delete a symlink, use `rm` with the link's name. Never add a trailing slash to a symlink that points to a directory: `rm -r mylink/` goes *through* the link and deletes the contents of the real directory.

### Relative targets are relative to the link

A symlink's path, if it's relative, is resolved from **the directory that contains the link**, not from where you were when you created it. This is the most common symlink mistake:

```console verify=output exit=1
$ cd "$(mktemp -d)"
$ mkdir backup
$ echo "colour = blue" > settings.conf
$ ln -s settings.conf backup/latest.conf
$ cat backup/latest.conf
cat: backup/latest.conf: No such file or directory
```

The link `backup/latest.conf` contains `settings.conf`, which the kernel looks for *inside `backup`*, where there's no such file. The fix is to write the path as seen from the link's folder: `ln -s ../settings.conf backup/latest.conf`. Alternatively, `cd` into the folder that will hold the link first, so that Tab completion shows you exactly what the link will see. An absolute target such as `/home/learner/notes.txt` always works, but breaks if the files are moved together to another place.

::exercise[current-release]

## Finding broken links

A symlink whose target doesn't exist is **broken** (or *dangling*). Nothing stops you from creating one, and links break silently when their target is deleted or renamed. In a coloured `ls` listing, Ubuntu usually highlights them in red.

`find` can list them. `-type l` matches every symlink. `-xtype` looks one step further, at the type of whatever the link points to: a working link to a file counts as `f`, but a broken link has nothing behind it and still counts as `l`. So `-xtype l` lists the broken ones:

```console verify=output
$ cd "$(mktemp -d)"
$ touch real.txt
$ ln -s real.txt good-link
$ ln -s gone.txt dead-link
$ find . -type l | sort
./dead-link
./good-link
$ find . -xtype l
./dead-link
```

`readlink -f` is handy for checking a single link: it prints where the link finally leads, and `readlink -e` (*existing*) does the same but fails with no output if the target is missing.

::exercise[sweep-broken-links]

## What you learned

- An inode holds everything about a file except its name; directories map names to inode numbers, and `ls -i` shows them.
- `ln a b` adds a hard link: another name for the same inode. The data lives until the last name is removed.
- Hard links can't point to directories or cross filesystems; symbolic links (`ln -s`) can, because they only store a path.
- A relative symlink target is resolved from the link's own directory; `readlink` shows the stored path and `readlink -f` the final one.
- `find -xtype l` finds broken symlinks.
