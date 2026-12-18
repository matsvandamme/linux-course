# Copying files over the network

Once you can log in with SSH, you can copy files over the same encrypted connection, with the same keys and the same `~/.ssh/config`. There are three tools for it, each good at something different: `scp` for a quick copy, `sftp` for browsing and scripted transfers, and `rsync` for keeping directories in sync.

> [!NOTE]
> This lesson's setup has already done the SSH lesson's homework for you: `peer`'s host key is in your `known_hosts`, and your key (`~/.ssh/id_ed25519`, made for you if you didn't have one) is installed on the peer. So nothing asks for a password. If something does, the password is `learner`. Reset Lesson puts `~/.ssh` back the way it was when you first opened this lesson.

## Remote paths

All three tools name a file on another machine the same way, as `[user@]host:path`:

- `peer:notes.txt` is `notes.txt` in your home directory on `peer`, because a relative path starts there;
- `peer:/etc/hostname` is an absolute path on `peer`;
- `peer:` alone is your home directory on `peer`;
- `alice@peer:` logs in as `alice`, and a `Host` alias from `~/.ssh/config` works in place of the host name.

The **colon** is what makes it remote. `scp notes.txt peer` without the colon copies to a local file called `peer`. That's a classic mistake, and a silent one.

## scp: a quick copy

`scp` works like `cp` with remote paths, in either direction:

```console verify=output
$ scp /etc/hostname peer:copied-hostname
$ ssh -n peer cat copied-hostname
linuxcourse
```

The file came from your container, whose host name is `linuxcourse`, and now sits in your home directory on `peer`. In your terminal, scp also shows a progress line with the size, speed and time. To copy the other way, put the remote path first: `scp peer:copied-hostname here.txt`.

Useful options:

- `-r` copies directories recursively;
- `-p` preserves modification times and permission bits;
- `-P port` chooses the SSH port. It's a capital P, because `-p` was already taken (ssh itself uses `-p`).

> [!NOTE]
> Since OpenSSH 9.0, scp uses the SFTP protocol underneath. The old SCP protocol had subtle security problems with how the remote side expanded file names. `scp -O` forces the old protocol for ancient servers that have no SFTP.

::exercise[round-trip]

## sftp: interactive and batch

`sftp` opens a session much like an old-fashioned FTP client, but over SSH:

```bash
sftp peer
```

At the `sftp>` prompt, `ls`, `cd`, `pwd` and `mkdir` work on the **remote** side, and the same commands with an `l` in front (`lls`, `lcd`, `lpwd`, `lmkdir`) work on the **local** side. `get file` downloads, `put file` uploads, `help` lists everything and `bye` ends the session.

For scripts, `-b file` (*batch mode*) reads the commands from a file instead of your keyboard:

```console verify=output
$ printf 'pwd\nls /etc/hostname\n' > /tmp/demo.sftp
$ sftp -b /tmp/demo.sftp peer
sftp> pwd
Remote working directory: /home/learner
sftp> ls /etc/hostname
/etc/hostname
```

Batch mode is strict on purpose: if a command such as `get`, `put`, `mkdir`, `cd` or `rm` fails, sftp stops and exits with a non-zero status, so a script notices. Two prefixes relax that per command:

- `-` ignores a failure, for example `-mkdir reports`, which would otherwise stop the batch when `reports` already exists;
- `@` doesn't echo the command.

Batch mode can't ask for a password, so it needs key-based login, which you have.

::exercise[sftp-batch]

## rsync: synchronising directories

`rsync` compares the source and the destination and sends only what's missing or changed, and only the changed parts of a changed file. A second run of the same command is almost instant. When a path contains `host:`, rsync starts `rsync` on the other machine through SSH and talks to it, so both machines need rsync installed. `-e` chooses the remote shell command, for example `-e 'ssh -p 2222'`.

The usual options:

| Option | Meaning |
|---|---|
| `-a` | *Archive*: recursive, and keeps symlinks, permissions, times, group, owner and device files (`-rlptgoD`) |
| `-v` | List the files it transfers |
| `-z` | Compress data on the way, which helps on slow links |
| `--progress` | Show the progress of each file |
| `-n` (`--dry-run`) | Show what would happen without changing anything |
| `--delete` | Delete files at the destination that no longer exist in the source |

### The trailing slash

rsync's one big trap: a **trailing slash on the source** means "the *contents* of this directory", and no slash means "the directory itself". Compare:

```console verify=output
$ mkdir -p /tmp/demo/sub && echo one > /tmp/demo/a.txt && echo two > /tmp/demo/sub/b.txt
$ rsync -a /tmp/demo peer:without-slash/
$ rsync -a /tmp/demo/ peer:with-slash/
$ ssh -n peer 'find without-slash with-slash -type f | sort'
with-slash/a.txt
with-slash/sub/b.txt
without-slash/demo/a.txt
without-slash/demo/sub/b.txt
```

Without the slash you get an extra `demo` level on the other side. A slash on the *destination* makes no difference. When in doubt, run the command with `-n` first: the file list shows exactly where everything will land.

> [!WARNING]
> `--delete` combined with a wrong slash or a typo in the destination can wipe out a directory full of files. Always do a dry run with `-n` first.

Add `--progress` to watch large transfers. The SSH lesson's `~/.ssh/config` aliases work here too: `rsync -av site/ coursepeer:public/`.

::exercise[rsync-mirror]

## What you learned

- A remote path is `[user@]host:path`, relative to your remote home directory. Forget the colon and you get a local copy.
- `scp` copies like `cp` (`-r`, `-p`, `-P port`) and uses SFTP underneath since OpenSSH 9.0.
- `sftp -b file` runs a batch of transfer commands and stops at the first failure, unless a command starts with `-`.
- `rsync -a` sends only differences over SSH. A trailing slash on the source copies the directory's contents, and `-n` shows what would happen first.
