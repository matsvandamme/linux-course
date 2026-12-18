# Ownership and sudo

`chmod` changes *what* each class may do. This lesson changes *who* is in those classes, by giving a file a new owner or a new group. Most of that needs root's power, so you'll also learn how to borrow it safely, one command at a time, with `sudo`.

## Who may change ownership?

The kernel has two simple rules:

- Only root may change a file's **owner**, so you can't pass your files off as someone else's.
- A file's owner may change its **group**, but only to a group they're a member of. Root may set any group.

Your account is only in the group `learner`, so both of these are refused, even though you own the file:

```console verify=output exit=1
$ cd ~/lessons/chown-and-sudo
$ touch mine.txt
$ chown root mine.txt
chown: changing ownership of 'mine.txt': Operation not permitted
```

`Operation not permitted` (rather than `Permission denied`) is the hint that you need privileges, not different permission bits.

## sudo: one command as root

`sudo` runs a single command as root, then drops you back to being yourself:

```console verify=output
$ whoami
learner
$ sudo whoami
root
```

`sudo` looks you up in its policy, the file `/etc/sudoers` and the files in `/etc/sudoers.d/`. `sudo -l` lists what you're allowed to run:

```console verify=output
$ sudo -l
Matching Defaults entries for learner on linuxcourse:
    env_reset, mail_badpass, secure_path=/usr/local/sbin\:/usr/local/bin\:/usr/sbin\:/usr/bin\:/sbin\:/bin\:/snap/bin, use_pty

User learner may run the following commands on linuxcourse:
    (ALL) NOPASSWD: ALL
```

The last line says you may run any command as any user (`(ALL)`), without a password (`NOPASSWD`). That's a convenience of this private practice machine. On a normal Ubuntu system, members of the `sudo` group may use `sudo`, and it asks for **your own** password, not root's; after that, it remembers you for 15 minutes in that terminal.

> [!TIP]
> Get into the habit of prefixing just the one command that needs root. `sudo -i` opens a whole root shell (`#` prompt), which is handy for a long admin session, but every command typed in it runs with no safety net.

`sudo -u` runs a command as some other user instead of root, which is a good way to test what that user can do:

```console verify=output
$ sudo -u nobody id
uid=65534(nobody) gid=65534(nogroup) groups=65534(nogroup)
```

::exercise[read-as-root]

## chown: change the owner (and group)

`chown` takes the new owner, optionally followed by a colon and a group:

| Command | Effect |
|---|---|
| `chown alice file` | Owner becomes `alice`; the group stays. |
| `chown alice:staff file` | Owner `alice`, group `staff`. |
| `chown alice: file` | Owner `alice`, group `alice`'s login group. |
| `chown :staff file` | Only the group changes, like `chgrp`. |
| `chown -R alice:staff dir` | The directory and everything inside it (`-R`, recursive). |

With `sudo`, it works:

```console verify=output
$ cd ~/lessons/chown-and-sudo
$ touch report.txt
$ sudo chown root:root report.txt
$ stat -c '%U %G %n' report.txt
root root report.txt
$ sudo chown learner: report.txt
$ stat -c '%U %G %n' report.txt
learner learner report.txt
```

Files owned by root in a directory that *you* own are a curious case: you can't change them, but you can still delete or rename them, because that's a change to your directory.

::exercise[hand-to-root]

## chgrp: change only the group

`chgrp group file` is the dedicated tool for the group; `-R` works here too. A typical use is sharing files with a service: the web server nginx runs as the user `www-data`, so giving your site's files the group `www-data` lets it read them through the group bits, while you stay the owner.

```console verify=output exit=1
$ cd ~/lessons/chown-and-sudo
$ touch page.html
$ chgrp www-data page.html
chgrp: changing group of 'page.html': Operation not permitted
```

You aren't a member of `www-data`, so this needs `sudo` too.

::exercise[web-group]

## A sudo trap: redirection

`sudo` only elevates the command it runs. **Redirections are done by your own shell before `sudo` even starts**, so this fails even though `echo` would run as root:

```console verify=output exit=1
$ sudo echo hello > /root/hello.txt
bash: /root/hello.txt: Permission denied
```

Your shell, running as `learner`, tried to open `/root/hello.txt` for writing. The usual fix is `tee`, which copies its input to a file and to the screen; run `tee` itself with `sudo`:

```console verify=output
$ echo hello | sudo tee /root/hello.txt
hello
$ sudo cat /root/hello.txt
hello
$ sudo rm /root/hello.txt
```

## What you learned

- Only root may change a file's owner; an owner may change the group only to one of their own groups.
- `sudo command` runs one command as root, as allowed by `/etc/sudoers`; `sudo -l` shows your rights, and `sudo -u user` runs as someone else.
- `chown user:group`, `chown :group` and `chgrp group` change ownership, and `-R` does it recursively.
- Redirections happen in your own shell, so use `| sudo tee file` to write somewhere only root can.
