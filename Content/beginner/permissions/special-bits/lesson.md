# umask and special bits

Two loose ends remain. Where do the permissions of a brand-new file come from? And what are the odd `s` and `t` letters you may have spotted on `/usr/bin/passwd` and `/tmp`? The answers are the **umask** and the three **special bits**.

## The umask: permissions you take away

When a program creates a file, it asks the kernel for a mode. Most programs ask generously: `touch` asks for `666` (`rw-rw-rw-`) for a file, and `mkdir` asks for `777` (`rwxrwxrwx`) for a directory. Then the kernel applies your **umask** (*user file-creation mask*): every bit that is set in the umask is **turned off** in the new file.

```console verify=output
$ umask
0022
$ umask -S
u=rwx,g=rx,o=rx
```

`0022` masks out `w` for the group and others. `umask -S` shows the opposite view: what the mask *allows*. So by default:

| Created by | Requested | umask `022` removes | Result |
|---|---|---|---|
| `touch` | `666` `rw-rw-rw-` | `----w--w-` | `644` `rw-r--r--` |
| `mkdir` | `777` `rwxrwxrwx` | `----w--w-` | `755` `rwxr-xr-x` |

Files don't get `x` from the umask, ever: the program never asked for it. That's why you need `chmod +x` for scripts.

### A mask, not a subtraction

It's tempting to compute `666 - 022 = 644`. That happens to work for `022`, but the umask is a **mask**: it switches bits off, and switching off a bit that's already off does nothing. Try a umask that masks `x` bits:

```console verify=output
$ cd ~/lessons/special-bits
$ umask 033
$ rm -f masked.txt && touch masked.txt
$ stat -c '%a %A %n' masked.txt
644 -rw-r--r-- masked.txt
```

Subtraction would predict `666 - 033 = 633`, which is nonsense (`rw--wx-wx`). Work bit by bit instead: `033` is `----wx-wx`. From `rw-rw-rw-`, it removes `w` from the group and others, and the `x` it also names was never there. Result: `rw-r--r--`, `644`.

A stricter umask is common on shared servers. With `027`, the group loses `w` and others lose everything:

```console verify=output
$ cd ~/lessons/special-bits
$ umask 027
$ rm -rf strict.txt strictdir && touch strict.txt && mkdir strictdir
$ stat -c '%a %A %n' strict.txt strictdir
640 -rw-r----- strict.txt
750 drwxr-x--- strictdir
```

The umask belongs to a process and is inherited by everything it starts. Setting it in your terminal lasts until that shell ends; to make it permanent, add a `umask` line to `~/.bashrc`.

::exercise[team-umask]

## The special bits

Besides the nine permission bits, every file has three more. In octal they form an extra digit **in front** of the usual three:

| Value | Bit | Shown in `ls -l` as |
|---|---|---|
| `4000` | **setuid** (set user ID) | `s` in the owner's `x` position |
| `2000` | **setgid** (set group ID) | `s` in the group's `x` position |
| `1000` | **sticky** (restricted deletion) | `t` in the other's `x` position |

```console verify=output
$ stat -c '%a %A %U %G %n' /usr/bin/passwd /usr/bin/crontab /tmp
4755 -rwsr-xr-x root root /usr/bin/passwd
2755 -rwxr-sr-x root crontab /usr/bin/crontab
1777 drwxrwxrwt root root /tmp
```

Because the letter takes the place of `x`, the case tells you whether `x` is there too: lowercase `s` or `t` means "special bit **and** `x`", uppercase `S` or `T` means "special bit, but **no** `x`". An uppercase `S` on a program is usually a mistake.

## setuid: run as the file's owner

Normally a program runs with *your* identity. When an executable has the **setuid** bit, the kernel runs it with the identity of the file's **owner** instead (its *effective* user ID).

`passwd` is the classic example. Changing your password means writing a new hash into `/etc/shadow`, which only root may change. `passwd` belongs to root and has setuid, so when you run it, it runs as root, and it's carefully written to let you change only your *own* password. `sudo` itself works the same way: it's a setuid-root program.

That power makes setuid programs a favourite target for attackers, so administrators keep an eye on the list. `find` can search by mode: `-perm -4000` means "at least the setuid bit is set".

```bash
find /usr/bin -perm -4000
```

> [!NOTE]
> Linux ignores setuid and setgid on scripts (files starting with `#!`); they only work on compiled programs. Setting setuid on your own shell script won't give it any extra power.

::exercise[find-setuid]

## setgid on a directory: shared folders

On an executable, **setgid** does for the group what setuid does for the owner: `crontab` above runs with the group `crontab`. On a **directory**, it does something else, and it's the one you'll use most: every file created inside gets the **directory's group**, instead of the creator's primary group, and new subdirectories inherit the setgid bit too.

That solves a classic team problem. Without it, each file in a shared folder would get its creator's private group, and colleagues couldn't edit it. Here's the effect, using the existing group `www-data`:

```console verify=output
$ cd ~/lessons/special-bits
$ mkdir -p demo && chmod 755 demo
$ sudo chgrp www-data demo
$ chmod 2775 demo
$ stat -c '%a %A %U %G %n' demo
775 drwxrwxr-x learner www-data demo
$ sudo chmod 2775 demo
$ stat -c '%a %A %U %G %n' demo
2775 drwxrwsr-x learner www-data demo
$ touch demo/new.txt
$ stat -c '%A %U %G %n' demo/new.txt
-rw-r--r-- learner www-data demo/new.txt
```

Look at the first `chmod 2775`: it reported no error, yet the `s` didn't appear. The kernel **silently clears** setgid when the person running `chmod` isn't a member of the file's group (and isn't root). You're not in `www-data`, so it took `sudo`. Always check the result with `stat` or `ls -l`.

> [!WARNING]
> Group membership is read when you log in. If someone adds you to a group, shells you already had open don't know about it: `id` (your current shell) won't list the new group, while `id learner` (the account database) will. Log in again, which here means typing `exit` and pressing Return for a fresh terminal, to pick it up.

::exercise[shared-folder]

## The sticky bit: /tmp

`/tmp` is `1777`: everyone may create files in it. Without anything else, `w` on a directory would also let everyone delete *everybody's* files there. The **sticky bit** (`t`) adds a rule: in this directory, you may delete or rename a file only if you own the file or the directory (or you're root).

```console verify=output
$ sudo touch /tmp/root-was-here
$ stat -c '%A %U %n' /tmp/root-was-here
-rw-r--r-- root /tmp/root-was-here
$ rm -f /tmp/root-was-here || echo "The sticky bit said no."
rm: cannot remove '/tmp/root-was-here': Operation not permitted
The sticky bit said no.
$ sudo rm /tmp/root-was-here
```

Compare that with the previous lessons: in a directory you can write to, you can normally delete anything. The sticky bit is the exception, and it's why shared drop folders usually have the mode `1777` or `1770`.

## What you learned

- New files get the mode the program asked for (`666` for files, `777` for directories) with the umask's bits switched off: a mask, not a subtraction.
- `umask 027` gives files `640` and directories `750`; set it per shell, or in `~/.bashrc`.
- The special bits are a fourth octal digit: setuid `4000`, setgid `2000`, sticky `1000`, shown as `s`, `s` and `t` (uppercase when `x` is missing).
- setuid runs a program as its owner (`passwd`, `sudo`); find them with `find /usr/bin -perm -4000`.
- A setgid directory gives new files its group, and the sticky bit on `/tmp` stops users deleting each other's files.
