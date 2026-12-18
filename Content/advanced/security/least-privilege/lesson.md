# Least privilege

The principle of **least privilege** says that every account and every program should have exactly the rights it needs, and nothing more. Most break-ins don't need a clever exploit: they find an account with no password, a forgotten sudo rule or a program that runs as root when it shouldn't. In this lesson you'll audit a system for those four classic weak spots and fix each one.

Your container has been seeded with problems to find. Some names are chosen at random, so your system won't look exactly like anyone else's.

## Who is root? Auditing /etc/passwd

The kernel doesn't care about user *names*. It checks the numeric **user ID**, and UID 0 is all-powerful. The name `root` is just the label `/etc/passwd` gives that number. So any line in `/etc/passwd` whose third field is `0` is another root account under a different name, and a favourite backdoor because it hides in a long list.

Print every account with UID 0:

```bash
awk -F: '$3 == 0 { print $1 }' /etc/passwd
```

`-F:` makes `:` the field separator, and the program prints the first field (the name) of each line whose third field (the UID) is 0. On a healthy system it prints only `root`. Here you'll see a second name.

Removing that account has a twist: `userdel` refuses, with a message like `userdel: user … is currently used by process 1`. It looks up processes by **UID**, and since the impostor shares UID 0 with root, every root process counts as "its" process. `userdel -f` forces the removal. Never add `-r` here: it would delete the impostor's home directory, which could be anywhere.

> [!WARNING]
> Don't fight an impostor with `pkill -u` or `usermod -u` either. Both act on UID 0, which means root itself.

## Empty passwords: auditing /etc/shadow

The password hashes live in `/etc/shadow`, readable only by root. Its second field holds the hash, or a marker:

| Second field | Meaning |
|---|---|
| `$y$…` | a real password hash (`$y$` is yescrypt, Ubuntu's default) |
| `!` or `!` in front of a hash | the password is **locked**: no password login |
| `*` | no password was ever set; used for system accounts |
| empty | **no password at all** |

An empty field is the dangerous one. Ubuntu's PAM configuration contains `pam_unix.so nullok`, and `nullok` means "allow an empty password", so `su` to such an account succeeds without asking anything. Find them:

```bash
sudo awk -F: '$2 == "" { print $1 }' /etc/shadow
```

`passwd -S` shows the same information per account: its second column is `P` (usable password), `L` (locked) or `NP` (no password).

```bash
sudo passwd -S -a
```

To fix an empty password without deleting the account (its owner still needs it), **lock** it with `sudo passwd -l name`, which puts a `!` in the field. The owner can get a real password later from `sudo passwd name`.

::exercise[fix-accounts]

## Programs that run as root: setuid and setgid

A program with the **setuid** bit runs with the rights of the file's owner, not the user who starts it. That's how `passwd` can write `/etc/shadow` for an ordinary user. In a long listing the bit shows as an `s` where the owner's `x` would be:

```console verify=output
$ stat -c '%A %U %n' /usr/bin/passwd /usr/bin/sudo /usr/bin/su
-rwsr-xr-x root /usr/bin/passwd
-rwsr-xr-x root /usr/bin/sudo
-rwsr-xr-x root /usr/bin/su
```

Every setuid-root program is code that ordinary users can make run as root, so the list should be short and every entry known. `find` builds the list:

```bash
sudo find / -xdev -perm -4000 -type f 2>/dev/null | sort
```

- `-perm -4000` matches files with *at least* the setuid bit (octal 4000) set; `-perm -2000` does the same for **setgid**, and `-perm /6000` matches either.
- `-xdev` stays on the root filesystem, so `find` doesn't wander into `/proc`.
- `2>/dev/null` hides "Permission denied" noise.

How do you tell a legitimate entry from a planted one? Ask the package manager who owns it. Everything Ubuntu installs belongs to a package, while `/usr/local` is reserved for the local administrator and no package puts files there:

```console verify=output exit=1
$ dpkg -S /usr/bin/passwd
passwd: /usr/bin/passwd
$ dpkg -S /usr/local/bin/sec-hello
dpkg-query: no path found matching pattern /usr/local/bin/sec-hello
```

A setuid copy of a general-purpose tool is the worst case. `find` can run any command with `-exec`, so a setuid-root `find` hands a root shell to anyone. Remove the bit with `sudo chmod u-s file` (and `g-s` for setgid), or delete the file if nothing needs it.

> [!TIP]
> Save today's list (`sudo find / -xdev -perm /6000 -type f | sort > setuid.baseline`) and compare it with `diff` next month. A new entry you didn't install is worth investigating.

## World-writable directories and the sticky bit

A directory that everyone can write to lets everyone create **and delete or rename** files in it, including other people's. That's why `/tmp` carries the **sticky bit**, shown as a `t` in the last position: in a sticky directory only a file's owner, the directory's owner or root may delete or rename the file.

```console verify=output
$ stat -c '%A %n' /tmp /var/tmp /srv/sec-dropbox
drwxrwxrwt /tmp
drwxrwxrwt /var/tmp
drwxrwxrwx /srv/sec-dropbox
```

`/srv/sec-dropbox` is world-writable without the sticky bit: any user can delete or replace anyone's uploads there. Find every such directory on the system:

```bash
sudo find / -xdev -type d -perm -0002 ! -perm -1000 2>/dev/null
```

`-perm -0002` means "others may write", and `! -perm -1000` means "and the sticky bit is *not* set". Fix one with `sudo chmod +t dir` (mode 1777) if it really must be shared, or `sudo chmod o-w dir` if it needn't be. World-writable *files* are a problem too, especially scripts that root runs: `find / -xdev -type f -perm -0002`.

::exercise[risky-files]

## Auditing sudo rules

`sudo` is the controlled way to hand out root rights, and its rules deserve the same scrutiny. Rules live in `/etc/sudoers` and in drop-in files under `/etc/sudoers.d/`, which `/etc/sudoers` pulls in with `@includedir /etc/sudoers.d`. Note that sudo skips drop-in files whose names contain a `.` or end in `~`, so `sec-team.conf` would be silently ignored.

Instead of reading every file, ask sudo what a user may do. `sudo -l -U user` lists another user's rights. Only root, or a user who may run any command as root, is allowed to ask:

```console verify=output
$ sudo -l -U sec-web
Matching Defaults entries for sec-web on linuxcourse:
    env_reset, mail_badpass, secure_path=/usr/local/sbin\:/usr/local/bin\:/usr/sbin\:/usr/bin\:/sbin\:/bin\:/snap/bin, use_pty

User sec-web may run the following commands on linuxcourse:
    (root) NOPASSWD: /usr/sbin/nginx -t
```

That is a good rule: one exact command, with its argument. The rules to worry about look like `ALL=(ALL:ALL) NOPASSWD: ALL` for someone who doesn't need it any more, or a "narrow" rule on a program that can start other programs, such as an editor like `vim`, a pager like `less`, or `find` and `tar`: each of those can spawn a root shell.

```console verify=output
$ sudo cat /etc/sudoers.d/sec-team
# Temporary: sec-intern needed root for the database migration (finished in March).
sec-intern ALL=(ALL:ALL) NOPASSWD: ALL

# sec-web may test the nginx configuration, and nothing else.
sec-web ALL=(root) NOPASSWD: /usr/sbin/nginx -t
```

Edit sudoers files only with `visudo`, which checks the syntax before saving. A broken sudoers file can lock everyone out of sudo:

```bash
sudo visudo -f /etc/sudoers.d/sec-team
sudo visudo -c
```

`visudo -f file` edits one file safely, and `visudo -c` checks every sudoers file and reports `parsed OK` for each. Afterwards, confirm the effect with `sudo -l -U` again: a user without rules gets `User … is not allowed to run sudo on linuxcourse.`

> [!NOTE]
> You, `learner`, have `NOPASSWD: ALL` in `/etc/sudoers.d/learner`. That's a deliberate convenience in a private practice container. On a shared server, prefer membership of the `sudo` group, which still asks for your password.

::exercise[drop-sudo-rule]

## What you learned

- Only `root` should have UID 0. `awk -F: '$3 == 0' /etc/passwd` finds impostors, and `userdel -f` removes them because they share root's processes.
- An empty second field in `/etc/shadow` means no password at all. Lock such accounts with `passwd -l`.
- `find / -xdev -perm -4000` lists setuid programs, `dpkg -S` tells you whether a package owns one, and world-writable directories need the sticky bit.
- `sudo -l -U user` shows what a user may run as root. Edit rules with `visudo` and remove the ones nobody needs.
