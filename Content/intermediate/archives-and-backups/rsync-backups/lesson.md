# Backups with rsync

A tar archive is a snapshot frozen in one file. For backups you run every night, you want something smarter: a copy that only transfers what changed, that can be kept as an exact mirror, and that can keep many days of history without storing everything many times. That's `rsync`.

## Copying with rsync -a

The basic form is `rsync [options] source destination`. You'll nearly always use `-a` (`--archive`), which is short for `-rlptgoD`:

| Letter | Keeps |
|---|---|
| `-r` | recurses into folders |
| `-l` | symbolic links as links |
| `-p` | permissions |
| `-t` | modification times |
| `-g`, `-o` | group and owner (the owner only when you run as root) |
| `-D` | device files (as root) and special files such as named pipes |

`-a` doesn't include ACLs (`-A`), extended attributes (`-X`) or hard links (`-H`). Add those when a backup must keep them.

### The trailing slash

One character changes what rsync copies. Your demo folder has a small `docs` folder:

```console verify=output
$ cd ~/lessons/rsync-backups/demo
$ rsync -a docs backup-a/
$ find backup-a | sort
backup-a
backup-a/docs
backup-a/docs/guides
backup-a/docs/guides/install.txt
backup-a/docs/guides/usage.txt
backup-a/docs/readme.txt
$ rsync -a docs/ backup-b/
$ find backup-b | sort
backup-b
backup-b/guides
backup-b/guides/install.txt
backup-b/guides/usage.txt
backup-b/readme.txt
```

- `docs` without a slash means "the folder `docs`": it lands **inside** the destination, as `backup-a/docs`.
- `docs/` with a slash means "the **contents** of `docs`": they land directly in `backup-b`.

Only the slash on the **source** matters. A slash on the destination makes no difference here. The usual pattern for a backup is `rsync -a source/ destination/`, slashes on both, so the destination becomes a copy of the source. rsync creates the destination folder itself, but not missing folders above it, unless you add `--mkpath`.

## Only what changed

Run the same copy twice, and the second run does nothing. `-i` (`--itemize-changes`) prints one line for each change rsync makes:

```console verify=output
$ cd ~/lessons/rsync-backups/demo
$ rsync -ai docs/ copy/
created directory copy
cd+++++++++ ./
>f+++++++++ readme.txt
cd+++++++++ guides/
>f+++++++++ guides/install.txt
>f+++++++++ guides/usage.txt
$ rsync -ai docs/ copy/
$ printf 'Step 2.\n' >> docs/guides/install.txt
$ touch -d '2026-06-01 12:00' docs/guides/install.txt
$ rsync -ai docs/ copy/
>f.st...... guides/install.txt
```

(`touch -d` set the file's modification time to a fixed date, so the example always looks the same.) Each code has 11 characters. The first says what happened: `>` means a file was transferred to the destination, and `c` that something was created. The second is the type: `f` for a file, `d` for a directory. After that, `+++` marks something new, `s` a changed size and `t` a changed modification time.

That second run shows rsync's **quick check**: a file is copied again only if its size or its modification time differs from the copy. That's why `-a`, which keeps the times, is what makes the next run fast. A copy made without `-t` gets new times, and the next run copies everything again.

### The delta-transfer algorithm

For a file that did change, rsync can send just the changed parts. The receiving side splits its old copy into blocks and sends a quick rolling checksum and a strong checksum for each. The sending side slides along its new version looking for blocks with matching checksums, then sends only the bytes that matched no block, plus instructions to reuse the rest.

Between two local folders, rsync skips all that and copies changed files whole (`--whole-file` is the default for local paths), because reading both versions from the same disk costs more than just writing the new one. Over a network, with a remote path such as `server:backup/`, the delta transfer is on by default. `--no-whole-file` forces it locally, so you can watch it work. Change one line in the middle of a 1.3 MB file:

```console verify=output
$ cd ~/lessons/rsync-backups/demo
$ seq 1 200000 > big.txt
$ rsync -a big.txt big-copy.txt
$ sed -i 's/^100000$/one hundred thousand/' big.txt
$ rsync -a --no-whole-file --stats big.txt big-copy.txt | grep -E '^(Literal|Matched) data'
Literal data: 1,142 bytes
Matched data: 1,287,767 bytes
```

`--stats` prints a summary of the transfer, and the `grep` keeps two of its lines. Only about 1 KB had to be sent: the block around the changed line. Everything else was rebuilt from blocks the receiver already had.

## Mirrors and --delete

By default rsync never deletes anything in the destination. If a file disappears from the source, the old copy stays in the backup. That's safe, but the backup is no longer a **mirror**. `--delete` removes destination files that no longer exist in the source.

`--delete` is also how backups get destroyed: swap source and destination by mistake, or point it at the wrong folder, and rsync deletes faithfully. So always do a **dry run** first. `-n` (`--dry-run`) goes through all the motions and reports them with `-i`, but changes nothing:

```console verify=output
$ cd ~/lessons/rsync-backups/demo
$ rm -f docs/readme.txt
$ rsync -ain --delete docs/ copy/ | grep deleting
*deleting   readme.txt
$ ls -1 copy
guides
readme.txt
$ rsync -a --delete docs/ copy/
$ ls -1 copy
guides
```

The dry run announced `*deleting readme.txt` and left it in place. The real run then removed it. (Without the `grep`, the dry run may also list `./` with a `t`, because deleting a file changed the folder's modification time.)

> [!WARNING]
> Read the dry run's output before you drop the `-n`. A list of deletions much longer than you expected usually means a missing trailing slash or swapped arguments.

::exercise[mirror-website]

## Snapshots with --link-dest

A mirror only holds the latest state. If a file was damaged on Monday and you notice on Thursday, the mirror has faithfully copied the damage. You want **snapshots**: one complete folder per day. Copying everything every day would fill the disk, and here hard links come to the rescue.

A **hard link** is a second name for the same inode, the on-disk object that holds a file's data. `--link-dest=DIR` tells rsync to compare each file with the older snapshot `DIR`. If a file is unchanged there, rsync makes a hard link to it instead of a new copy. Every snapshot looks complete, but unchanged files take up space only once:

```console verify=output
$ cd ~/lessons/rsync-backups/demo
$ mkdir -p snap
$ rsync -a docs/ snap/day1/
$ printf 'Step 3.\n' >> docs/guides/usage.txt
$ rsync -a --link-dest=../day1 docs/ snap/day2/
$ stat -c '%h %n' snap/day2/guides/*
2 snap/day2/guides/install.txt
1 snap/day2/guides/usage.txt
$ [ snap/day1/guides/install.txt -ef snap/day2/guides/install.txt ] && echo "same inode"
same inode
```

`%h` is the number of hard links, the names an inode has. `install.txt` has two names now, one in each snapshot, and `-ef` confirmed that both names lead to the same inode. `usage.txt` changed, so day 2 has its own copy. `ls -i` shows the inode numbers themselves, which differ from machine to machine:

```bash
ls -i snap/day1/guides snap/day2/guides
du -sh snap/day1 snap/day2
du -sh snap/day2
```

`du` counts each inode only once per run. Given both snapshots, it shows day 2 as small, because its unchanged files were already counted under day 1. Given day 2 alone, it shows the full size, because the snapshot really is complete. Delete `day1` and day 2 still has every file: the data stays until its last name is gone.

Two details catch everyone. First, a **relative** `--link-dest` path is relative to the **destination** folder, not to where you are. From `snap/day2/`, the older snapshot is `../day1`. If the path is wrong, rsync warns and quietly makes a full copy:

```console verify=output
$ cd ~/lessons/rsync-backups/demo
$ rsync -a --link-dest=snap/day1 docs/ snap/day3/
--link-dest arg does not exist: /home/learner/lessons/rsync-backups/demo/snap/day3/snap/day1
$ stat -c '%h %n' snap/day3/guides/install.txt
1 snap/day3/guides/install.txt
```

In scripts, an absolute path such as `--link-dest="$PWD/snap/day1"` avoids the problem.

Second, linked files are shared, so **never edit a file inside a snapshot**: the change would appear in every snapshot that shares it. rsync itself is safe here, because it writes an updated file under a temporary name and renames it into place, which gives it a new inode.

::exercise[link-snapshot]

## What you learned

- `rsync -a source/ dest/` copies recursively and keeps permissions and times. The slash on the source means "the contents".
- The quick check skips files whose size and modification time match, and the delta-transfer algorithm sends only changed blocks, mainly over the network.
- `--delete` makes an exact mirror, and `-n` with `-i` shows what would happen before you let it.
- `--link-dest` builds complete daily snapshots in which unchanged files are hard links. A relative path there is relative to the destination.
