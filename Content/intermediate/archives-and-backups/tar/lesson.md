# Archives with tar

Sooner or later you need to move a whole folder in one piece: to another machine, into a backup, or into a release download. On Linux, the tool for that is `tar`. It's older than Linux itself, and it still packs most of the source code and backups you'll meet.

## Archive or compression?

Two jobs are easy to mix up:

- An **archive** bundles many files into one, recording each file's name, contents, permissions, owner and modification time. That's what `tar` does.
- **Compression** makes a single stream of bytes smaller. That's what `gzip`, `xz` and `zstd` do, and they know nothing about files or folders.

A `.tar` file is the bundle on its own, about as big as the files inside it. A `.tar.gz` is that bundle squeezed through `gzip` afterwards. This lesson is about the bundle, and the next one is about the squeezing.

The name comes from *tape archive*: tar writes its members one after another, like files on a tape, each behind a small header that describes it. Keep that picture in mind, because it explains a lot of tar's behaviour.

## Create and list

Your lesson folder has a small project to practise on, in `~/lessons/tar/demo`. Every tar command needs a **mode**, and `-f` names the archive file:

| Option | Mode |
|---|---|
| `-c` (`--create`) | Create a new archive |
| `-t` (`--list`) | List the members of an archive |
| `-x` (`--extract`) | Extract members |
| `-r` (`--append`) | Add members to the end of an existing archive |

```console verify=output
$ cd ~/lessons/tar/demo
$ tar -cf project.tar --sort=name project
$ tar -tf project.tar
project/
project/README.md
project/logs/
project/logs/app.log
project/src/
project/src/app.sh
project/src/lib.sh
```

`-cf project.tar` means "create, into the file `project.tar`". Put `-f` last in a group of short options, because the next word is its value: `-cf project.tar` works, while `-fc project.tar` makes `c` the archive name and leaves tar without a mode, so it fails. You'll also see the old style without a dash, `tar cf project.tar project`, which means the same.

By default tar stores files in whatever order the file system hands them over, which can differ from one machine to the next. `--sort=name` sorts them, so the same folder always gives the same archive and the same listing.

Add `-v` (`--verbose`) to `-t` for a long listing like `ls -l`: mode, owner, size, date and name. Here's the mode and name of each member:

```console verify=output
$ cd ~/lessons/tar/demo
$ tar -tvf project.tar | awk '{print $1, $6}'
drwxr-xr-x project/
-rw-r--r-- project/README.md
drwxr-xr-x project/logs/
-rw-r--r-- project/logs/app.log
drwxr-xr-x project/src/
-rwxr-xr-x project/src/app.sh
-rw-r--r-- project/src/lib.sh
```

With `-c`, `-v` prints each name as tar adds it, and with `-x` as it extracts it.

## Extract, and choose where

`-x` recreates the members **in the current directory**. `-C dir` (`--directory`) makes tar change into `dir` first, so you don't have to `cd`. Name members after the archive to extract only those, and use `-O` (`--to-stdout`) to print a member instead of writing it:

```console verify=output
$ cd ~/lessons/tar/demo
$ mkdir -p restore one
$ tar -xf project.tar -C restore
$ find restore -type f | sort
restore/project/README.md
restore/project/logs/app.log
restore/project/src/app.sh
restore/project/src/lib.sh
$ tar -xf project.tar -C one project/src/lib.sh
$ find one | sort
one
one/project
one/project/src
one/project/src/lib.sh
$ tar -xOf project.tar project/README.md
# Project

Notes about the project.
```

> [!WARNING]
> Extracting overwrites files of the same name without asking. Before you extract an archive from someone else, list it with `-t` and extract into an empty folder with `-C`.

## Member names: relative, never absolute

Each member's name is stored exactly as you typed the path. Archive an absolute path and watch what tar does:

```console verify=output
$ cd ~/lessons/tar/demo
$ tar -cf hostname.tar /etc/hostname
tar: Removing leading `/' from member names
$ tar -tf hostname.tar
etc/hostname
$ tar -cf hostname2.tar -C /etc hostname
$ tar -tf hostname2.tar
hostname
```

GNU tar strips the leading `/`, both when it creates and when it extracts. Extracting `hostname.tar` therefore creates `etc/hostname` **under the current directory**, not over the real `/etc/hostname`. That is a safety feature: an archive can't scribble over system files just because someone ran `tar -x` in the wrong place. `-P` (`--absolute-names`) turns the stripping off, and you almost never want it.

The second command shows the clean way to control names: `-C /etc` changed directory *before* adding `hostname`, so the member is just `hostname`. The message is printed on standard error and tar still succeeds, so it's harmless, but it's a sign that you could have chosen the names more carefully.

## Appending with -r

Because members simply follow one another, tar can add new ones to the end of an archive without touching the rest. `-r` takes the same arguments as `-c`:

```console verify=output exit=2
$ cd ~/lessons/tar/demo
$ printf 'Version 2\n' > CHANGES.txt
$ tar -rf project.tar CHANGES.txt
$ tar -tf project.tar | tail -n 2
project/src/lib.sh
CHANGES.txt
$ gzip -kf project.tar
$ tar -rf project.tar.gz CHANGES.txt
tar: Cannot update compressed archives
tar: Error is not recoverable: exiting now
```

The last command fails on purpose: a compressed archive can't be appended to, because tar would have to decompress and recompress the whole stream. If you append the same file twice, the archive holds two copies, and extracting keeps the later one.

::exercise[append-day3]

## Leaving things out with --exclude

`--exclude=PATTERN` skips every file or folder whose name matches a shell-style wildcard. Quote the pattern so the shell doesn't expand it first:

```console verify=output
$ cd ~/lessons/tar/demo
$ tar -cf no-logs.tar --sort=name --exclude='*.log' project
$ tar -tf no-logs.tar
project/
project/README.md
project/logs/
project/src/
project/src/app.sh
project/src/lib.sh
$ tar -cf no-logdir.tar --sort=name --exclude=project/logs project
$ tar -tf no-logdir.tar
project/
project/README.md
project/src/
project/src/app.sh
project/src/lib.sh
```

A few rules are worth knowing:

- A pattern isn't anchored: `*.log` matches log files at any depth, and `logs` alone would match a folder called `logs` anywhere.
- When a folder is excluded, everything inside it is skipped too.
- Leave the trailing slash off folders. `--exclude=project/logs/` matches nothing at all, and tar says nothing about it.
- `--exclude-vcs` skips version-control folders such as `.git`, and `--exclude-caches` skips the contents of folders marked as caches with a `CACHEDIR.TAG` file.

The most common mistake is the order. `--exclude` only applies to the names that come **after** it, and modern tar refuses to guess:

```console verify=output exit=2
$ cd ~/lessons/tar/demo
$ tar -cf oops.tar project --exclude='*.log'
tar: The following options were used after non-option arguments.  These options are positional and affect only arguments that follow them.  Please, rearrange them properly.
tar: --exclude ‘*.log’ has no effect
tar: Exiting with failure status due to previous errors
```

::exercise[bundle-site]

## Permissions and owners

Every member's header records its mode, its owner and group (both as a name and as a number), and its modification time. Whether you get them back depends on who extracts.

### Modes and your umask

As an ordinary user, tar passes each mode through your **umask**, which removes permission bits from new files. Here the umask is `0022`, which removes write permission for the group and for others. `-p` (`--preserve-permissions`) applies the archived modes exactly:

```console verify=output
$ cd ~/lessons/tar/demo
$ umask
0022
$ mkdir -p modes && printf 'shared\n' > modes/shared.txt && chmod 666 modes/shared.txt
$ tar -cf modes.tar modes
$ mkdir -p plain kept
$ tar -xf modes.tar -C plain
$ tar -xpf modes.tar -C kept
$ stat -c '%a %n' plain/modes/shared.txt kept/modes/shared.txt
644 plain/modes/shared.txt
666 kept/modes/shared.txt
```

When **root** extracts, `-p` is the default.

### Owners: names or numbers

An ordinary user can't give files away, so everything you extract belongs to you. Root extracts with the archived owners by default, and here a subtle point matters: tar stores both a **name** and a **number**, and by default it looks the name up on the machine doing the extraction. `--owner` lets you see this. It records the name `www-data` with the number 5000, while this system's `www-data` has the number 33:

```console verify=output
$ cd ~/lessons/tar/demo
$ printf 'hello\n' > web.txt
$ tar -cf web.tar --owner=www-data:5000 --group=www-data:5000 web.txt
$ tar -tvf web.tar | awk '{print $2, $6}'
www-data/www-data web.txt
$ tar -tvf web.tar --numeric-owner | awk '{print $2, $6}'
5000/5000 web.txt
$ mkdir -p by-name by-number
$ sudo tar -xf web.tar -C by-name
$ sudo tar -xf web.tar -C by-number --numeric-owner
$ stat -c '%U %u %n' by-name/web.txt by-number/web.txt
www-data 33 by-name/web.txt
UNKNOWN 5000 by-number/web.txt
```

By default, root restored the owner **by name**, as user 33 on this machine. With `--numeric-owner`, it used the number 5000 from the archive, which has no name here. Neither is wrong. Names are right when you move files between machines whose users match by name. Numbers are right when you restore a whole system from a rescue disk, whose own `/etc/passwd` has nothing to do with the system you're restoring.

::exercise[keep-modes]

## What you learned

- tar bundles files and their metadata into one archive: `-c` creates, `-t` lists, `-x` extracts and `-r` appends. `-f` names the archive, and `--sort=name` makes the result reproducible.
- Member names are relative. tar strips a leading `/`, and `-C` sets the directory both for adding and for extracting.
- `--exclude` takes unanchored wildcards, must come before the names it applies to, and needs folder names without a trailing slash.
- Ordinary users get modes filtered by their umask unless they use `-p`. Root restores owners by name unless it's given `--numeric-owner`.
