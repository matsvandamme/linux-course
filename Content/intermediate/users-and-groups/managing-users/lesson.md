# Managing users

You've read the account databases. Now you'll change them: create accounts, set passwords, modify and lock accounts, and remove them cleanly. Ubuntu gives you two families of tools for this, and knowing which one does what saves you from half-created accounts.

## Two tools for one job

`useradd`, `usermod` and `userdel` come from the *shadow* suite, the same on every Linux distribution. They're compiled programs that do exactly what their options say and nothing more.

`adduser` and `deluser` are Debian's friendlier front ends, which Ubuntu inherits. They're Perl scripts that apply local policy, ask questions, and call the low-level tools for you:

```console verify=output
$ head -n 1 /usr/sbin/adduser
#! /usr/bin/perl
$ file -b /usr/sbin/useradd | cut -d, -f1
ELF 64-bit LSB pie executable
```

Use `adduser` when you're creating an account by hand at the keyboard. Use `useradd` in scripts and on other distributions, where `adduser` may not exist or may be a plain link to `useradd`.

## useradd: exactly what you asked for

`useradd -D` prints the defaults it uses when you don't say otherwise:

```console verify=output
$ useradd -D
GROUP=100
HOME=/home
INACTIVE=-1
EXPIRE=
SHELL=/bin/sh
SKEL=/etc/skel
CREATE_MAIL_SPOOL=no
LOG_INIT=yes
```

Watch what a bare `useradd` produces:

```console verify=output
$ sudo useradd zoe
$ getent passwd zoe | cut -d: -f1,5,6,7
zoe::/home/zoe:/bin/sh
$ test -d /home/zoe || echo "zoe has no home directory"
zoe has no home directory
$ sudo getent shadow zoe | cut -d: -f2
!
```

The passwd entry *points at* `/home/zoe`, but the directory doesn't exist; the shell is the minimal `/bin/sh`, not bash; and the password field is `!`, so there's no password yet. (`GROUP=100` is ignored here, because `USERGROUPS_ENAB yes` in `/etc/login.defs` gives zoe her own group instead.) This is the classic useradd surprise: the account looks fine in `/etc/passwd`, but logging in lands in `/` with no settings.

Remove her and do it properly. These options are the ones you'll use most:

| Option | Meaning |
|---|---|
| `-m` | Create the home directory and copy the files from `/etc/skel` into it. |
| `-s SHELL` | Login shell, for example `/bin/bash`. |
| `-c TEXT` | The comment (GECOS) field, usually the full name. |
| `-u UID` | A specific UID instead of the next free one. |
| `-G g1,g2` | Supplementary groups. |

```console verify=output
$ sudo userdel zoe
$ sudo useradd -m -s /bin/bash -c "Zoe Example" zoe
$ getent passwd zoe | cut -d: -f1,5,6,7
zoe:Zoe Example:/home/zoe:/bin/bash
$ stat -c '%a %U:%G' /home/zoe
750 zoe:zoe
$ sudo ls -A /home/zoe
.bash_logout
.bashrc
.profile
```

The three files are copies of `/etc/skel`, the **skeleton directory**. Anything an administrator puts there is copied into every new home directory created afterwards. The mode `750` comes from `HOME_MODE` in `/etc/login.defs`: other users can't look inside.

## adduser: the friendly front end

Run without options, `adduser` is interactive. It picks a UID, creates the user's private group and home directory, copies `/etc/skel`, then asks for a password and for the details that go into the comment field:

```bash
sudo adduser yann
```

You'd type a password twice, then a full name, room number and phone numbers (Return skips each), and confirm. `adduser` stores those details comma-separated in the comment field. Options make it non-interactive, which is how you'd use it in a script:

```console verify=output
$ sudo adduser --quiet --disabled-password --comment "Yann Example" yann
$ getent passwd yann | cut -d: -f1,5,6,7
yann:Yann Example,,,:/home/yann:/bin/bash
$ id -nG yann
yann users
$ stat -c '%a %U:%G' /home/yann
750 yann:yann
```

Notice what you got without asking: bash as the shell, a home directory, and membership of the `users` group. Those are Ubuntu's defaults in `/etc/adduser.conf`. `--disabled-password` leaves the password field as `!`, so you'd set one later.

::exercise[create-alice]

## Passwords: passwd and chpasswd

`passwd` on its own changes *your* password: it asks for the current one first, then the new one twice. As root, `passwd NAME` sets someone else's password without asking for the old one:

```bash
sudo passwd zoe
```

For scripts and bulk changes, `chpasswd` reads `name:password` lines from its standard input:

```bash
echo 'zoe:a-long-practice-passphrase' | sudo chpasswd
```

> [!WARNING]
> A password typed on a command line can end up in your shell history and is briefly visible to other users in the process list. Use `chpasswd` with a file or a pipe from a password manager, never with a real password typed into `echo` on a shared machine.

`passwd -S` summarises an account's password state. The second field is `P` (usable password), `L` (locked) or `NP` (no password):

```console verify=output
$ sudo passwd -S zoe | cut -d' ' -f1,2
zoe L
```

zoe shows `L` because her password field is still `!`: as far as `passwd` is concerned, an account with no password set is locked.

## Changing accounts: usermod

`usermod` changes an existing account. It takes the same letters as `useradd` where it can:

| Option | Effect |
|---|---|
| `-s SHELL` | Change the login shell. |
| `-c TEXT` | Change the comment field. |
| `-d DIR -m` | Set a new home directory and move the old contents there. |
| `-l NEWNAME` | Rename the account. Nothing else changes, not even the home directory. |
| `-L` / `-U` | Lock or unlock the password by adding or removing the `!` in front of the hash. |
| `-e YYYY-MM-DD` | Expire the whole account on that day. An empty value removes the expiry. |
| `-aG g1,g2` | Add supplementary groups. That one has a trap, covered in the next lesson. |

Locking a password and changing the shell to `/usr/sbin/nologin` are the usual way to retire an account without deleting it: the user's files, UID and history stay intact, and you can reverse it.

```console verify=output
$ sudo usermod -s /usr/sbin/nologin zoe
$ getent passwd zoe | cut -d: -f7
/usr/sbin/nologin
$ sudo usermod -e 2030-12-31 zoe
$ sudo chage -l zoe | grep 'Account expires' | tr -s '\t' ' '
Account expires : Dec 31, 2030
```

> [!NOTE]
> A locked password isn't a fully locked account. It blocks password logins, but root can still switch to the user, and other methods such as SSH keys may still work. For a complete stop, lock the password **and** expire the account or set the shell to `nologin`.

::exercise[retire-bob]

## Removing accounts: userdel and deluser

`userdel NAME` removes the lines from `/etc/passwd`, `/etc/shadow` and `/etc/group`, and nothing else. The home directory stays behind. `-r` also removes the home directory and the mail spool:

```console verify=output
$ sudo userdel -r zoe
userdel: zoe mail spool (/var/mail/zoe) not found
$ test -d /home/zoe || echo "/home/zoe is gone"
/home/zoe is gone
```

The message is harmless: zoe never received mail, so there was no spool file to delete.

`deluser` is the front-end equivalent. It keeps the home directory unless you say `--remove-home`, and it can also search the whole filesystem for the user's files with `--remove-all-files`, optionally saving them first with `--backup`:

```console verify=output
$ sudo deluser --quiet --remove-home yann
$ getent passwd yann || echo "no such user"
no such user
```

> [!TIP]
> Files a deleted user owned *outside* their home directory aren't removed. They keep the old UID, and `ls -l` shows that bare number instead of a name. If a new account later receives the same UID, it silently inherits those files. `sudo find / -xdev -nouser` lists such orphans.

::exercise[remove-carol]

## What you learned

- `useradd` is the low-level tool: without `-m` it creates no home directory, and its default shell is `/bin/sh`. `adduser` is Ubuntu's interactive Perl front end with friendlier defaults.
- New home directories are filled from `/etc/skel`.
- `passwd` sets a password interactively, and `chpasswd` sets them in bulk from `name:password` lines.
- `usermod` changes shells, comments, names and expiry dates, and `-L`/`-U` lock and unlock passwords.
- `userdel -r` or `deluser --remove-home` removes the account together with its home directory.
