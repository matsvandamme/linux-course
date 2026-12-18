# The directory tree

Log in to almost any Linux system, a laptop, a web server or a Raspberry Pi, and you'll find the same folders: `/etc`, `/home`, `/usr`, `/var`. That's no accident. The layout follows the **Filesystem Hierarchy Standard** (FHS), and once you know it, you know where to look for settings, programs and logs on machines you've never seen before.

## The top of the tree

In Shell basics you met the root directory, `/`. List it:

```bash
ls /
```

You'll see about twenty names. Here's what the most important ones hold:

| Directory | What lives there |
|---|---|
| `/etc` | System-wide configuration files |
| `/home` | Users' home directories, such as `/home/learner` |
| `/root` | The home directory of the administrator, *root* |
| `/usr` | Installed software: programs, libraries, documentation |
| `/var` | Data that changes while the system runs: logs, caches, queues |
| `/tmp` | Temporary files that anyone can create |
| `/proc` | Live information about processes and the kernel |
| `/sys` | Live information about devices and drivers |
| `/dev` | Device files: the kernel's devices, shown as files |
| `/run` | Runtime data since the last boot, such as process ID files |
| `/opt` | Add-on software packages, each in its own folder |
| `/srv` | Data this machine serves, for example a website |
| `/mnt`, `/media` | Places to attach other filesystems: by hand, or removable media |
| `/boot` | The kernel and boot loader files |

> [!LIMITATION]
> Your Linux runs in a container, which shares the Mac's virtual machine kernel instead of booting its own. So `/boot` is empty here, and `/dev` holds only a handful of devices, with no disks. On a real installation, both are full.

## Two questions that sort every file

The FHS sorts files by asking two questions about them:

- **Static or variable?** Static files, like programs and documentation, only change when an administrator installs or updates something. Variable files, like logs, change all the time.
- **Shareable or not?** Shareable files could be used by several machines at once. Unshareable ones, like a lock file, belong to one machine.

That's why programs and logs live far apart. `/usr` holds static, shareable files, so it could even be mounted read-only. Everything that is written while the system runs goes to `/var` instead. Configuration in `/etc` is static but specific to this machine.

## /etc: configuration

`/etc` holds configuration files: plain text files that control how programs behave. The FHS says no programs may live in `/etc`. For example, the machine's name is stored there:

```console verify=output
$ cat /etc/hostname
linuxcourse
```

You'll spend a lot of time in `/etc` later in this course: `/etc/passwd` lists the accounts, `/etc/fstab` the filesystems to mount, and most services keep a subfolder of their own, such as `/etc/nginx`.

## /home and /root: your files

Each user gets a home directory under `/home`. The shell stores yours in the variable `HOME`, and that's where `~` and a bare `cd` take you:

```console verify=output
$ echo $HOME
/home/learner
```

The administrator's home is not under `/home` but at `/root`, on the root filesystem, so that root can still work when other disks, such as one holding `/home`, aren't available. Don't confuse `/root`, a home directory, with `/`, the *root directory*.

## /usr: the installed system

Despite the name, `/usr` isn't about users. It holds the bulk of the installed system:

- `/usr/bin`: most commands, such as `ls`, `cat` and `nano`;
- `/usr/sbin`: commands for system administration;
- `/usr/lib`: libraries the programs use;
- `/usr/share`: data that doesn't depend on the processor type, such as manuals in `/usr/share/man` and documentation in `/usr/share/doc`;
- `/usr/local`: a separate, mostly empty tree with its own `bin`, `etc`, `share` and so on, for software the administrator installs **by hand**. Package updates never touch it, which is the whole point.

### /bin is a symbolic link

Older systems kept the most essential commands in `/bin`, `/sbin` and `/lib`, so that a machine could start even if `/usr` was on a separate disk. Ubuntu, like Debian, has since **merged** them into `/usr`. The old names still exist, as *symbolic links*: signposts that point to another path. `readlink` prints where a link points:

```console verify=output
$ readlink /bin /sbin /lib
usr/bin
usr/sbin
usr/lib
```

So `/bin/ls` and `/usr/bin/ls` are the same file reached by two paths. You'll learn how links work in *Links and inodes*.

## /var and /tmp: data that changes

`/var` is for *variable* data. Its most important subfolders are:

| Folder | Contents |
|---|---|
| `/var/log` | Log files, such as `/var/log/dpkg.log`, the package installation log |
| `/var/lib` | State that programs keep between runs, such as the package database in `/var/lib/dpkg` |
| `/var/cache` | Data that can be rebuilt if deleted, such as downloaded packages in `/var/cache/apt` |
| `/var/spool` | Queues of work waiting to be done, such as outgoing mail |
| `/var/tmp` | Temporary files that must survive a reboot |

`/tmp` is the place for short-lived files, and every user can write there. Programs must not expect anything they put in `/tmp` to still be there later: Ubuntu empties it at every boot and removes files older than 30 days. `/var/tmp` is kept across reboots.

> [!TIP]
> When something goes wrong, `/var/log` is usually the first place to look. Settings live in `/etc`, logs in `/var/log`, and the programs themselves in `/usr/bin`.

The next exercise puts this into practice. Imagine you've written a small program and are installing it by hand, without a package manager. A real installation would need `sudo` to write into `/usr` and `/etc`, so you'll build a miniature root directory in your lesson folder instead, using `mkdir -p` and `touch` from Shell basics.

::exercise[place-the-files]

## /proc and /dev: the kernel as files

Some directories don't hold files stored on any disk. The kernel invents their contents on the fly, every time you look.

### /proc

`/proc` is a **virtual filesystem**. Its files describe the system and every running process, and they cost no disk space:

```console verify=output
$ stat -f -c %T /proc
proc
$ stat -c %s /proc/uptime
0
```

`stat -f -c %T` names the type of filesystem a path is on, here `proc`; `stat -c %s` prints a file's size. `/proc/uptime` claims to be empty, yet `cat /proc/uptime` prints two numbers: the seconds since the system started, and the seconds spent in the idle process. The kernel produces the text when you read it.

Every running process has a folder in `/proc` named after its **process ID** (PID). In bash, `$$` expands to the shell's own PID, so `/proc/$$` is the folder about the shell you're typing into:

```console verify=output
$ cat /proc/$$/comm
bash
$ readlink /proc/$$/cwd
/home/learner
```

`comm` holds the command's name, and `cwd` is a link to its current working directory: the kernel always knows where each process is. `/sys` works similarly for devices and drivers. You'll explore both properly in *A first look at /proc and /sys*.

::exercise[visit-your-process]

### /dev

In Linux, devices appear as files in `/dev`, so programs can read from and write to them with ordinary file operations. A few exist on every system:

| Device | Behaviour |
|---|---|
| `/dev/null` | Discards everything written to it; reading gives nothing |
| `/dev/zero` | Reading gives endless zero bytes |
| `/dev/random`, `/dev/urandom` | Reading gives random bytes |
| `/dev/tty` | The terminal of the current process |

On a real machine you'd also find disks such as `/dev/sda` or `/dev/nvme0n1`. The `file` command tells you what kind of thing a path is; for a device it shows two numbers, which the kernel uses to identify the driver and the device:

```console verify=output
$ file /dev/null
/dev/null: character special (1/3)
```

A *character* device handles data as a stream of bytes. You'll meet `file` again in the next lesson.

## What you learned

- The FHS gives every Linux system the same layout: configuration in `/etc`, homes in `/home` (and `/root`), software in `/usr`, changing data in `/var`.
- Static files and variable files are kept apart, which is why logs live in `/var/log` and not next to their programs.
- Software you install by hand goes under `/usr/local`; on Ubuntu, `/bin`, `/sbin` and `/lib` are links into `/usr`.
- `/tmp` is temporary and cleared at boot, while `/var/tmp` survives reboots.
- `/proc` and `/dev` are the kernel's view of processes and devices, presented as files; `/proc/$$` describes your own shell.
