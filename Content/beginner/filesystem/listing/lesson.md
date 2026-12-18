# Listing in depth

Plain `ls` shows names. Add a few options and it tells you what each entry is, who owns it, how big it is and when it last changed. This lesson teaches you to read every column of a long listing, and introduces two commands that dig even deeper: `stat` and `file`.

## The long listing

The examples in this lesson start with `cd "$(mktemp -d)"`, which creates a fresh, empty scratch directory under `/tmp` and moves you into it. They also use `touch -d` to give the files a fixed date, so that your output matches the lesson exactly (`touch -h` dates a symbolic link itself rather than the file it points to); you'll learn how that works further down. `echo text > file` writes a line of text into a file, and `ln -s` creates a symbolic link, a signpost to another file, which *Links and inodes* explains in full.

```console verify=output
$ cd "$(mktemp -d)"
$ echo "Buy milk" > notes.txt
$ mkdir photos
$ ln -s notes.txt todo
$ touch -d '2024-03-01 09:30' notes.txt photos
$ touch -h -d '2024-03-01 09:30' todo
$ ls -ld notes.txt photos todo
-rw-r--r-- 1 learner learner    9 Mar  1  2024 notes.txt
drwxr-xr-x 2 learner learner 4096 Mar  1  2024 photos
lrwxrwxrwx 1 learner learner    9 Mar  1  2024 todo -> notes.txt
```

`-l` asks for the **long format**. `-d` lists a directory itself instead of its contents; without it, `ls -l photos` would list what's *inside* `photos`. Take the first line apart, column by column:

| Column | Example | Meaning |
|---|---|---|
| 1 | `-rw-r--r--` | The **file type** (first character), then the **permission bits** (nine characters) |
| 2 | `1` | The **link count**: how many names this file has |
| 3 | `learner` | The **owner** |
| 4 | `learner` | The **group** |
| 5 | `9` | The **size** in bytes: "Buy milk" plus a newline |
| 6 | `Mar  1  2024` | The **modification time** (mtime) |
| 7 | `notes.txt` | The **name**; for a symbolic link, also `-> target` |

The permission bits and the owner and group columns get a whole module of their own, *Permissions*. Link counts are explained in *Links and inodes*.

When you list a whole directory with `ls -l`, the first line says something like `total 12`. That's the disk space the listed files use, in blocks of 1024 bytes, not the number of files.

## File types

The very first character tells you what kind of thing an entry is:

| Character | Type |
|---|---|
| `-` | Regular file: text, a program, a picture, anything with data |
| `d` | Directory |
| `l` | Symbolic link |
| `c` | Character device, such as `/dev/null` |
| `b` | Block device, such as a disk; there are none in this container |
| `p` | Named pipe (FIFO), a channel one program writes into and another reads from |
| `s` | Socket, a connection point that programs use to talk to each other |

> [!LIMITATION]
> This container has no disks of its own and no programs listening on sockets in the filesystem, so you won't find `b` or `s` entries here. On a real installation, `ls -l /dev` shows block devices such as `/dev/sda`, and `/run` holds sockets.

You can make a named pipe yourself with `mkfifo`. `stat -c` prints just the fields you ask for: `%A` is the type and permissions as `ls -l` shows them, `%F` the type in words, and `%n` the name:

```console verify=output
$ cd "$(mktemp -d)"
$ mkfifo pipe
$ stat -c '%A %F' pipe
prw-r--r-- fifo
$ stat -c '%A %n' /dev/null
crw-rw-rw- /dev/null
```

::exercise[spot-the-pipe]

## Sizes people can read

`-h` (*human-readable*) adds a unit to each size: `K`, `M`, `G`. These are powers of 1024, so `1K` is 1024 bytes. If you want powers of 1000, as disk makers use, write `--si` instead. `truncate -s` sets a file's size, which makes a quick test file:

```console verify=output
$ cd "$(mktemp -d)"
$ truncate -s 2500000 video.mp4
$ touch -d '2024-03-01 09:30' video.mp4
$ ls -l video.mp4
-rw-r--r-- 1 learner learner 2500000 Mar  1  2024 video.mp4
$ ls -lh video.mp4
-rw-r--r-- 1 learner learner 2.4M Mar  1  2024 video.mp4
$ ls -l --si video.mp4
-rw-r--r-- 1 learner learner 2.5M Mar  1  2024 video.mp4
```

2,500,000 bytes is 2.38 mebibytes, which `ls` rounds **up** to `2.4M`, and 2.5 megabytes with `--si`.

## Hidden files and other useful options

Names that begin with a dot are **hidden**: `ls` skips them unless you add `-a` (*all*). Your home directory has a few:

```bash
ls -a ~
```

You'll see `.bashrc` and `.profile`, the settings bash reads when it starts, along with two special entries: `.`, the directory itself, and `..`, its parent. `-A` (*almost all*) shows the hidden files but leaves out `.` and `..`. Nothing is secret about hidden files: the dot only keeps configuration files out of the way.

A few more options combine well with `-l`:

| Option | Effect |
|---|---|
| `-t` | Sort by modification time, newest first |
| `-S` | Sort by size, largest first |
| `-r` | Reverse the order |
| `-d` | List directories themselves, not their contents |
| `-i` | Show each file's inode number |

So `ls -lt` puts the most recently changed files at the top, and `ls -ltr` puts them at the bottom, right above your prompt, which is handy in a long directory.

## Timestamps

Every file carries three timestamps, and many filesystems record a fourth:

| Timestamp | Short name | Changes when |
|---|---|---|
| Access | atime | The file's contents are read |
| Modify | mtime | The file's contents are written |
| Change | ctime | The file's *information* changes: its name, permissions, owner, link count, or its contents |
| Birth | btime | Set once, when the file is created |

`ls -l` shows the mtime. `ls -lu` shows the atime instead, and `ls -lc` the ctime. Notice that the year appeared in the listings above: `ls` shows the time of day only for timestamps from the last six months, and the year for anything older.

`stat` shows them all at once:

```bash
stat ~/.bashrc
```

Its output lists the size, the number of disk blocks, the inode, the link count, the permissions with the owner and group, and then the four timestamps, `Access`, `Modify`, `Change` and `Birth`, each to the nanosecond. Rewriting the atime on every single read would cost a disk write each time, so Linux is lazy about it by default (the `relatime` behaviour): it updates the atime only if the old one is no later than the mtime or ctime, or more than a day old. So don't rely on the atime to tell you exactly when a file was last read.

### Setting timestamps with touch

`touch` sets a file's atime and mtime to the current time, creating the file if it doesn't exist. With `-d` it sets them to any date you describe instead, and `touch -m` changes only the mtime:

```console verify=output
$ cd "$(mktemp -d)"
$ touch -d '2024-03-01 09:30' report.txt
$ stat -c '%y' report.txt
2024-03-01 09:30:00.000000000 +0000
$ touch -d '2021-12-24' report.txt
$ ls -l report.txt
-rw-r--r-- 1 learner learner 0 Dec 24  2021 report.txt
```

`%y` is the mtime in full; `+0000` means the time is in UTC, the time zone of this system. `-d` understands many formats, such as `'2024-03-01 09:30'`, `'yesterday'` or `'3 days ago'`. You can't set the ctime this way: the kernel updates it itself whenever anything about the file changes, including running `touch`.

::exercise[back-in-time]

## What's inside? file

On Linux, a file's name says nothing binding about its contents. A file called `photo.jpg` can hold plain text, and a program doesn't need a `.exe` ending to run. The `file` command looks *inside* a file. It checks for special types first, then for "magic numbers", known byte patterns at the start of many formats, and finally tries to recognise text:

```console verify=output
$ cd "$(mktemp -d)"
$ echo "Just some words" > photo.jpg
$ file photo.jpg
photo.jpg: ASCII text
$ file -b /usr/bin/ls | cut -d, -f1
ELF 64-bit LSB pie executable
```

`photo.jpg` turned out to be text, despite its name. `-b` (*brief*) leaves out the file name, and `cut -d, -f1` keeps only the part before the first comma; the full description also names your processor type. *ELF* is the format of Linux programs.

::exercise[true-type]

## What you learned

- `ls -l` shows type and permissions, link count, owner, group, size, modification time and name; `-d` lists a directory itself.
- The first character is the file type: `-`, `d`, `l`, `c`, `b`, `p` or `s`.
- `-h` gives readable sizes in powers of 1024, `-a` shows hidden dot-files, and `-t`, `-S` and `-r` sort.
- Files have an atime, an mtime and a ctime (and often a birth time); `stat` shows them all, and `touch -d` sets the atime and mtime.
- `file` identifies a file by its contents, not its name.
