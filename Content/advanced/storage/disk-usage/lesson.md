# Disk usage

"The disk is full" is one of the most common alerts a Linux administrator gets. `df` tells you *which* filesystem is full; this lesson is about finding out *what* filled it. You'll use `du` to measure directories, `sort -h` to rank them, `find -size` to hunt down large files, and `ncdu` to browse it all interactively. Along the way you'll see why two tools can disagree about the size of the same file.

Your lesson folder, `~/lessons/disk-usage`, contains `srv`, a small imitation of a server's data directory with logs, a cache, uploads and backups. Somewhere in it is a file that's eating space.

## du: how much space does this use?

`du` (*disk usage*) walks a directory tree and adds up the space each file occupies. On its own it prints a line for every subdirectory, which is a lot. These options make it useful:

| Option | Meaning |
|---|---|
| `-h` | Human-readable sizes (`4.0K`, `24M`, `1.1G`), in powers of 1024. |
| `-s` | Summarise: one total per argument, no subdirectories. |
| `-d N`, `--max-depth=N` | Show totals only down to N levels below each argument. |
| `-a` | Include files, not just directories. |
| `-c` | Add a grand total line. |
| `-x` | Stay on one filesystem: don't descend into other mounts. |

Start with the total, then go one level deeper:

```bash
cd ~/lessons/disk-usage
du -sh srv
du -h -d 1 srv
```

## Ranking with sort -h

`du`'s output comes in directory order, not size order. `sort -h` (*human-numeric*) understands the `K`, `M` and `G` suffixes, so it sorts `900K` below `24M`. Plain `sort -n` would compare only the numbers and put `900K` above `24M`.

```bash
du -h -d 1 srv | sort -h
```

The biggest entry is now at the bottom. Repeat one level deeper inside it, and you'll find the culprit in a few steps. To see the ten largest files and directories anywhere in a tree, combine `-a` with `sort` and `tail`:

```bash
du -ah srv | sort -h | tail -n 10
```

On a real server you'd start at `/` with `sudo`, and you'd add `-x` so that `du` doesn't wander into `/proc` or other mounted filesystems. `2>/dev/null` hides the complaints about files that vanish while `du` is reading:

```bash
sudo du -xh -d 1 / 2>/dev/null | sort -h
```

::exercise[space-hog]

## Apparent size and allocated size

`ls -l` and `du` answer different questions:

- `ls -l` shows a file's **apparent size**: how many bytes you'd read from it, from the first to the last.
- `du` shows its **allocated size**: how much disk space its blocks occupy.

Filesystems hand out space in whole blocks, usually 4 KiB on ext4. A 3-byte file still takes a full block:

```console verify=output
$ printf 'hi\n' > tiny.txt
$ du -h tiny.txt
4.0K	tiny.txt
$ du -h --apparent-size tiny.txt
3	tiny.txt
$ rm tiny.txt
```

So a directory of thousands of tiny files uses far more disk than its apparent size suggests. `--apparent-size` makes `du` add up apparent sizes instead.

The difference can go the other way too. A **sparse file** has *holes*: ranges that were never written. The filesystem allocates no blocks for a hole, and reading it returns zeros. `truncate -s` sets a file's length without writing anything, so it makes a perfectly sparse file:

```console verify=output
$ truncate -s 1G thin.img
$ stat -c '%s bytes apparent, %b blocks allocated' thin.img
1073741824 bytes apparent, 0 blocks allocated
$ du -h thin.img
0	thin.img
$ du -h --apparent-size thin.img
1.0G	thin.img
$ rm thin.img
```

`stat`'s `%s` is the apparent size and `%b` the number of allocated blocks (of `%B` bytes each, 512 here). `ls -s` shows the allocated size alongside the name.

Virtual machine disks, database files and the disk images you'll make later in this module are often sparse. They look huge in `ls`, use little real space, and grow as data is written into them. Two things to watch for:

- Copying a sparse file with a tool that doesn't understand holes writes all those zeros out. GNU `cp` detects holes by default (`--sparse=auto`), and `rsync` needs `--sparse`.
- Deleting a big sparse file frees almost nothing, so when you're hunting for space, trust `du`, not `ls`.

::exercise[sparse-file]

## find -size: files over a threshold

`du` works directory by directory. When you want a list of individual large files, `find -size` is quicker. `-size +N` means *more than N*, `-size -N` *less than N*, and a bare `N` *exactly N*. The unit follows the number:

| Suffix | Unit |
|---|---|
| `c` | bytes |
| `k` | KiB (1024 bytes) |
| `M` | MiB |
| `G` | GiB |

```bash
find ~/lessons/disk-usage/srv -type f -size +1M
find ~/lessons/disk-usage/srv -type f -size +1M -exec ls -lh {} +
```

`-type f` limits the search to regular files, and `-exec ls -lh {} +` shows the details of every match. `find` compares the **apparent** size, so a sparse file counts by its length, not its blocks.

> [!WARNING]
> `find` rounds the file's size **up** to whole units before comparing. With `M`, a 1-byte file counts as 1 MiB, so `-size -1M` ("less than 1 MiB") only matches empty files, and a file of exactly 1 MiB is not `+1M`. When the boundary matters, use a smaller unit, for example `-size +1048576c` or `-size -1024k`.

Two more `find` options help on a real system: `-xdev` stays on one filesystem, like `du -x`, and `-printf '%s %p\n'` prints each file's size in bytes before its path, ready for `sort -n`.

::exercise[big-files]

## ncdu: browsing interactively

`ncdu` (*NCurses Disk Usage*) scans a directory once and then lets you browse the result, biggest first:

```bash
ncdu ~/lessons/disk-usage/srv
```

Use the arrow keys or `j`/`k` to move, Return to enter a directory and the left arrow to go back. `a` toggles between allocated and apparent sizes, `g` shows percentage bars, `d` deletes the selected item after asking, and `q` quits. For a whole system, run `sudo ncdu -x /`; `-x` again stays on one filesystem.

## When df and du disagree

Sometimes `df` says a filesystem is full, but `du` can't find the space. The usual reason is a **deleted file that a process still has open**. Deleting a file removes its name, but the kernel only frees its blocks when the last process closes it. A log file deleted while the daemon is still writing to it keeps growing, invisibly. `lsof +L1` lists open files whose link count is below 1, that is, deleted ones:

```bash
sudo lsof +L1
```

Restart the process, or truncate the file through `/proc/PID/fd/N`, to get the space back. The other usual suspects are a filesystem mounted *over* a directory that already contained files, which hides those files from `du`, and running out of inodes rather than blocks, which `df -i` reveals.

## What you learned

- `du -h -d 1 DIR | sort -h` ranks directories by size; `du -ah | sort -h | tail` finds the largest items, and `-x` keeps `du` on one filesystem.
- `ls -l` shows apparent size and `du` allocated size: tiny files round up to a block, and sparse files allocate nothing for their holes.
- `find -size +N[ckMG]` finds files over a size, compares apparent sizes, and rounds up to whole units.
- `ncdu` browses usage interactively, and `lsof +L1` finds deleted files that are still holding space.
