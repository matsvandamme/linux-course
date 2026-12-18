# Privilege escalation pitfalls

Most real break-ins don't need a clever exploit. An attacker gets a foothold as an unimportant user, then looks for a way to become root, and finds one that somebody left lying around: a setuid copy of `find`, a script that root runs and everybody can edit, a `sudo` rule that "only" allows an editor. This lesson is a defender's view. You'll learn what those mistakes look like, how to find them with the tools you already know, and how to remove them.

The container is seeded with weaknesses to find. Some names are random, so your system won't look exactly like anyone else's. The exercises ask you to *find and fix* them, not to exploit them.

## One rule explains almost everything

Root runs programs and reads files. If an ordinary user can change something that root **executes**, **reads as code** or **uses to decide what to execute**, then that user effectively is root. The rest of this lesson is that rule applied to different places: special permission bits, scripts and configuration read by root, search paths, and `sudo` rules. In the earlier lessons you saw the pieces: capabilities split root's power, seccomp and LSMs limit what a process may do. None of them helps against a file that root happily executes on the attacker's behalf.

The **GTFOBins** project is the catalogue defenders use for the "program that can run other programs" side of this. It lists ordinary Unix binaries and, for each, the functions that can be abused when the binary has the SUID bit, a `sudo` rule or a file capability. `find` appears there with a shell, file-read and file-write function in both the SUID and the sudo context. You use it to check your own setuid files and sudo rules against; it isn't a list of exploits, just of what a program can do.

## Setuid and setgid files

You know the setuid bit from the *Permissions* module: a program with it runs as the file's owner. A **setuid-root** program is code that any user can make run as root, so each one is a part of the attack surface and the list of them should be short and known. The setgid bit does the same for the group. A setgid program with group `shadow` can read `/etc/shadow`, because that file is readable by its group.

Audit them with `find`. `-perm -4000` matches files that have the setuid bit, `-perm -2000` the setgid bit, `-xdev` stays on one file system and `-type f` skips directories:

```bash
sudo find / -xdev -type f \( -perm -4000 -o -perm -2000 \) 2>/dev/null
```

On a fresh system this lists the usual suspects: `sudo`, `su`, `passwd`, `mount` and a couple of dozen more. How do you tell a legitimate entry from a planted one? A package owns the legitimate files, and `dpkg -S` knows which one. Nothing installs into `/usr/local`, `/opt` or `/var/lib` on its own:

```console verify=output exit=1
$ dpkg -S /usr/bin/sudo
sudo: /usr/bin/sudo
$ dpkg -S /usr/local/bin/si-report
dpkg-query: no path found matching pattern /usr/local/bin/si-report
```

(`si-report` is a harmless script of this lesson's third exercise, but the same question applies to anything you find.) Here is the list for the places where nothing should be installed. Only the directories are shown, because the file names are random:

```console verify=output
$ sudo find /opt /var/lib -xdev -type f \( -perm -4000 -o -perm -2000 \) | xargs -r -n1 dirname | sort
/opt/si-tools
/var/lib/si-spool
```

To see why a setuid copy of a general-purpose program is so dangerous, make one yourself, in your lesson folder, and look at who `find` runs `id` as:

```console verify=output
$ mkdir -p ~/lessons/privilege-escalation/demo
$ cd ~/lessons/privilege-escalation/demo
$ sudo install -m 4755 /usr/bin/find ./find-copy
$ stat -c '%A %U %n' find-copy
-rwsr-xr-x root find-copy
$ ./find-copy . -maxdepth 0 -exec id \;
uid=1000(learner) gid=1000(learner) euid=0(root) groups=1000(learner)
$ sudo rm find-copy
```

`find -exec` starts any command, and that command inherits the *effective* user ID 0. The real user ID is still yours (`uid=1000`), but file permission checks use the effective ID. Any program with an "execute this" option has the same property, which is why GTFOBins lists editors, pagers, archivers and interpreters. Remove the bit with `sudo chmod u-s,g-s file`, or delete the file if nothing needs it.

Two more facts help in an audit. Linux ignores the setuid and setgid bits on **scripts** (the execve(2) man page says so), so a setuid shell script is no escalation by itself, but a setuid *interpreter* is. And capabilities (`getcap -r / 2>/dev/null`) belong on the same list: a file with `cap_setuid` or `cap_dac_override` is as good as a setuid-root program.

## World-writable files that root uses

The permission "others may write" (`-perm -0002`) is fine on `/tmp` with its sticky bit and almost nowhere else. A world-writable *file* that root reads as code is a direct path to root. `/etc/profile.d/*.sh` are sourced by every login shell, including root's, so whoever can edit one runs commands as every user who logs in afterwards:

```console verify=output
$ sudo find /etc -xdev -type f -perm -0002
/etc/profile.d/si-env.sh
$ stat -c '%A %U:%G %n' /etc/profile.d/si-env.sh
-rw-rw-rw- root:root /etc/profile.d/si-env.sh
```

Under `/etc` there should be no results at all. The same applies to directories with `-type d` (add `! -perm -1000` to skip the ones with the sticky bit).

::exercise[weak-files]

## Scripts and jobs that run as root

Cron jobs, systemd services and timers, init scripts and `sudo`-started helpers all run code as root without anybody watching. Each of them is a place where "who can change this?" matters. This image has cron installed but not running (there's no init system in this container), so nothing fires on its own. But the audit is the same one you'd do on a real server: read the job, then check **every file it executes or reads and every directory on the way**.

```console verify=output exit=1
$ cat /etc/cron.d/si-rotate
# Rotate the si-app log. The job runs as root.
SHELL=/bin/bash
PATH=/usr/sbin:/usr/bin:/sbin:/bin
*/5 * * * * root /opt/si-jobs/rotate.sh
$ pgrep -x cron
```

(The `pgrep` has no output and exits with 1: cron isn't running. On a real system the job would run every five minutes.) The cron(8) manual states the rule for the file itself: `/etc/crontab` and the files in `/etc/cron.d` must be owned by root and must not be group- or other-writable. The **script** deserves the same care, and so does anything it pulls in. `namei -l` prints the owner and mode of each part of a path, which makes the weak link visible:

```bash
namei -l /opt/si-jobs/rotate.sh
```

Read the output from the top: `/`, then `opt`, then `si-jobs`, then the script. For every line the owner should be `root` and the mode should not end in a `w` for group or others, since the owner of a file can always change its mode, and anybody who can write into a *directory* can rename or replace the files in it, even if the files themselves are locked. The weak link can be:

- the script itself (mode `rwxrwxrwx`, or owned by a service account),
- a file it `source`s, which is code too (`source rotate.conf` runs whatever is in it),
- any directory above them that others can write to,
- a program the script calls without a full path, which brings us to the search path.

::exercise[root-script]

## PATH hijacking

When a script runs `df`, something has to decide which `df` that is. The shell walks the directories in `$PATH` from left to right and runs the first match. If an attacker controls a directory that comes earlier than the real one, their program wins:

```console verify=output
$ mkdir -p ~/lessons/privilege-escalation/demo/bin
$ cd ~/lessons/privilege-escalation/demo
$ printf '#!/bin/sh\necho "this is not the real df"\n' > bin/df
$ chmod +x bin/df
$ PATH=$PWD/bin:$PATH df -h /
this is not the real df
```

Nothing here needed any privilege. The danger comes when the same lookup happens in a root process with a path that an attacker can influence or write to. Typical forms:

- a **writable directory early in root's `PATH`**, or `.` (the current directory) or an empty entry in it, which means "the current directory";
- a root script that calls commands **by name** (`df`, `tar`, `cp`) from a directory an attacker can write to;
- a `secure_path` in `sudoers` that lists a writable directory.

The `secure_path` setting is `sudo`'s defence: when it is set, commands that `sudo` starts see that fixed `PATH`, not the caller's. It only helps while every directory in it belongs to root and isn't writable by others. Look at how one is set for `si-ops`, and at the directory in front:

```console verify=output
$ sudo -l -U si-ops | grep -o 'secure_path=[^,]*' | tail -n 1
secure_path=/opt/si-bin\:/usr/local/sbin\:/usr/local/bin\:/usr/sbin\:/usr/bin\:/sbin\:/bin
$ stat -c '%A %U %n' /opt/si-bin
drwxrwxrwx root /opt/si-bin
```

(`sudo` prints one `secure_path` for the system default and one for the user-specific setting that overrides it, so `tail -n 1` keeps the last. It escapes the colons with backslashes.) `/usr/local/bin/si-report` runs `df -h /` by name, as root, for `si-ops`. With `/opt/si-bin` first and writable by anybody, whoever puts a program called `df` there gets it run as root next time `si-report` is started. The fix is on the directory (`root`-owned, mode 755) or on the setting: remove the entry, or use only absolute paths in the scripts. It can also be both, which is better.

## sudo rules that are really root shells

`sudo` is the controlled way to let people run something as root, and a rule is only as safe as the program it names. "Once sudo executes a program," says the sudoers(5) manual, "that program is free to do whatever it pleases, including run other programs", and it names the usual suspects: *shells, editors, pagers, mail and terminal programs*. GTFOBins' sudo list is longer: `find`, `tar`, `less`, `vim`, `env`, interpreters such as `python`... A rule such as

```text
si-dev ALL=(root) NOPASSWD: /usr/bin/find
```

doesn't mean "may search files". It means "may run any command as root", through `find . -exec /bin/sh \; -quit` (GTFOBins' entry for `find` under *Sudo*). The same holds for a pager like `less`, where typing `!/bin/sh` opens a shell (GTFOBins lists it under *Sudo*), and for editors such as `vim`, which can run shell commands.

Other pitfalls in the same family, from sudoers(5):

- **Subtracting from ALL doesn't work.** `bill ALL = ALL, !SHELLS` can be bypassed by copying a shell to another name. The manual calls such restrictions advisory at best. Allow the few things people need, instead of everything minus a few.
- **Wildcards match across words.** `%operator ALL = /bin/cat /var/log/messages*` also allows `sudo cat /var/log/messages /etc/shadow`, because arguments are matched as one string.
- **Editors:** let people edit one specific file with `sudoedit` (`sudo -e`). It runs the editor as *you* on a temporary copy and copies the result back, so there's no root editor to escape from. The manual calls it a better solution than restricting editors.
- **NOEXEC:** a tag that stops a dynamically-linked program from running further programs. It helps for a pager or editor, but the manual's "Preventing shell escapes" section lists where it doesn't work (statically-linked programs, for one), so treat it as a second line, not the first.

Fix a rule by naming one exact command with its arguments, such as `/usr/bin/tail -n 100 /var/log/si-app/app.log`, or by removing it. `sudo -l -U <user>` shows what a user is really allowed, and `sudo visudo -c` checks the syntax of every sudoers file (a broken one can lock everybody out of `sudo`).

::exercise[weak-sudo]

## An audit routine

Put these checks into a routine and run it after every change and every new server. Each one answers "what could turn a small foothold into root?":

| Question | Command |
|---|---|
| Which setuid and setgid files exist, and does a package own them? | `find / -xdev -type f \( -perm -4000 -o -perm -2000 \)`, then `dpkg -S` |
| Which files carry capabilities? | `getcap -r / 2>/dev/null` |
| Who may do what through sudo? | `sudo -l -U <user>`, `sudo cat /etc/sudoers /etc/sudoers.d/*`, `sudo visudo -c` |
| Is anything world-writable that shouldn't be? | `find /etc /usr /opt -xdev -type f -perm -0002`; directories: `find / -xdev -type d -perm -0002 ! -perm -1000` |
| What runs as root on a schedule? | `/etc/crontab`, `/etc/cron.*`, `sudo crontab -l`, systemd units and timers (`ExecStart=` lines in `/etc/systemd/system` and `/usr/lib/systemd/system`) |
| Can anyone but root change what those jobs run? | `namei -l` on each script and on everything it sources |
| Which directories are on root's search paths? | `sudo sh -c 'echo $PATH'`, the `secure_path` of `sudo -l`, `PATH=` lines in cron files |
| Who has UID 0 or no password? | `awk -F: '$3 == 0' /etc/passwd`, `sudo awk -F: '$2 == ""' /etc/shadow` |

The checks look for *changes* as much as for problems: save today's output, compare it with `diff` next week, and investigate every difference you didn't make. Fixing one finding is easy. What takes discipline is making the audit a habit, and giving every new file the question "who can change this, and who runs it?".

## What you learned

- If a user can change something root executes, reads as code or uses to decide what to run, that user is root. The rest follows from that rule.
- Audit setuid and setgid files with `find / -xdev -type f \( -perm -4000 -o -perm -2000 \)` and `dpkg -S`; a setuid copy of a program that can run other programs (GTFOBins) is a root shell. Linux ignores the bits on scripts, but not on interpreters, and capabilities (`getcap -r`) count too.
- World-writable files under `/etc`, scripts and configuration read by root, and the directories above them must belong to root and not be writable by others; `namei -l` shows every link in the chain.
- A writable directory early in a search path (`PATH` or sudo's `secure_path`) lets an attacker's program replace the one root meant to run. Use absolute paths and safe directories.
- A sudo rule is only as safe as the program it names: avoid shells, editors, pagers and anything with an "execute" option. Use exact commands, `sudoedit`, and check with `sudo -l -U` and `visudo -c`.
