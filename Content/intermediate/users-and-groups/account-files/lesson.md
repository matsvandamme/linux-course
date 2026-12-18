# The account databases

When you log in, run `ls -l` or type `sudo`, Linux has to answer two questions: *who is this?* and *which groups do they belong to?* The kernel itself only knows numbers, a **user ID** (UID) and a list of **group IDs** (GIDs) on every process. The names, home directories, shells and passwords that go with those numbers live in a handful of plain text files in `/etc`. In this lesson you'll learn to read every field of them.

## /etc/passwd: one line per account

Each account is one line of seven fields, separated by colons. Look up yours and root's:

```console verify=output
$ getent passwd learner
learner:x:1000:1000::/home/learner:/bin/bash
$ getent passwd root
root:x:0:0:root:/root:/bin/bash
```

Reading `root:x:0:0:root:/root:/bin/bash` from left to right:

| # | Field | Example | Meaning |
|---|---|---|---|
| 1 | Login name | `root` | The name you log in with. |
| 2 | Password | `x` | Historically the password hash. `x` means "the hash is in `/etc/shadow`". |
| 3 | UID | `0` | The number the kernel actually uses. UID 0 is the superuser, whatever its name. |
| 4 | GID | `0` | The account's **primary group**, as a number. |
| 5 | Comment (GECOS) | `root` | Free text, usually the full name. It may be empty, as it is for `learner`. |
| 6 | Home directory | `/root` | Where the login shell starts and where `~` points. |
| 7 | Login shell | `/bin/bash` | The program started at login. |

Most lines in `/etc/passwd` aren't people at all. Services such as `www-data` or `messagebus` run under their own accounts so that a compromised service can't touch everybody's files. Their shell is usually `/usr/sbin/nologin`, which prints a polite refusal and exits, so nobody can log in as them interactively.

`/etc/passwd` is readable by everyone, on purpose: `ls -l` needs it to turn the UID stored with each file into a name.

## UID ranges

The number tells you what kind of account you're looking at. Debian and Ubuntu follow the ranges in Debian Policy, and `/etc/login.defs` sets the range `useradd` picks ordinary UIDs and GIDs from:

```console verify=output
$ awk '$1 ~ /^(UID|GID)_(MIN|MAX)$/ { print $1, $2 }' /etc/login.defs
UID_MIN 1000
UID_MAX 60000
GID_MIN 1000
GID_MAX 60000
$ awk '$1 ~ /^#SYS_UID_(MIN|MAX)$/ { print $1, $2 }' /etc/login.defs
#SYS_UID_MIN 100
#SYS_UID_MAX 999
```

The system range is commented out, which means "use the built-in default", and the defaults are shown. Together:

| Range | Used for |
|---|---|
| 0 | root |
| 1–99 | System accounts with fixed numbers, the same on every Debian or Ubuntu machine (`daemon` is 1, `www-data` is 33). |
| 100–999 | System accounts created by packages as they're installed, so the number varies from machine to machine. |
| 1000–59999 | People. The first account created is usually 1000, which is why `learner` has it. (`useradd` allows up to 60000; `adduser` stops at 59999.) |
| 65534 | `nobody`, an account that owns nothing and can do almost nothing. |

## /etc/group: groups and their members

Groups have their own database of four fields: name, password (`x` again), GID, and a comma-separated list of members.

```console verify=output
$ getent group sudo adm learner
sudo:x:27:
adm:x:4:syslog
learner:x:1000:
```

`adm` has one listed member, `syslog`. `sudo` has none: on Ubuntu its members get administrator rights, and the `learner` account in this course gets them another way, which you'll see in the sudoers lesson.

There's a subtlety in that member list. It only holds **supplementary** members. Your **primary** group is field 4 of your passwd line, and you're never listed as a member of it in `/etc/group`. `id` combines both sources:

```console verify=output
$ id learner
uid=1000(learner) gid=1000(learner) groups=1000(learner)
```

By default Ubuntu gives every new user a **user private group** with the same name, so the primary group is usually just "you". When a primary group is shared, you have to translate the GID in `/etc/passwd` into a name yourself, or let `id` do it.

::exercise[primary-group]

## /etc/shadow: the secrets

Password hashes used to sit in field 2 of `/etc/passwd`, readable by every user, who could then try to crack them offline. They moved to `/etc/shadow`, which ordinary users can't read. Compare the permissions:

```console verify=output
$ stat -c '%A %U:%G %n' /etc/passwd /etc/group /etc/shadow /etc/gshadow
-rw-r--r-- root:root /etc/passwd
-rw-r--r-- root:root /etc/group
-rw-r----- root:shadow /etc/shadow
-rw-r----- root:shadow /etc/gshadow
```

```console verify=output exit=1
$ head -n 1 /etc/shadow
head: cannot open '/etc/shadow' for reading: Permission denied
```

With `sudo` you can read it. A shadow line has nine fields:

| # | Field | Meaning |
|---|---|---|
| 1 | Login name | Matches `/etc/passwd`. |
| 2 | Password hash | The hashed password, or a marker (see below). |
| 3 | Last change | The day the password was last changed, counted in days since 1 January 1970. `0` means "must change at next login". |
| 4 | Minimum age | Days that must pass before the password may be changed again. |
| 5 | Maximum age | Days after which the password must be changed. `99999` means "practically never". |
| 6 | Warning period | Days of warning before the password expires. |
| 7 | Inactivity period | Days after expiry during which the old password is still accepted, to change it. |
| 8 | Account expiry | The day (again in days since 1970) the whole account stops working. |
| 9 | Reserved | Unused. |

Here's the `learner` line, in pieces. Field 3 is a date, so it differs from day to day and is left out:

```console verify=output
$ sudo getent shadow learner | cut -d: -f2 | cut -c1-7
$y$j9T$
$ sudo getent shadow learner | cut -d: -f4-
0:99999:7:::
$ sudo getent shadow root daemon | cut -d: -f1,2
root:*
daemon:*
```

The start of a hash names the algorithm: `$y$` is **yescrypt**, the default on Ubuntu 24.04, and `j9T` encodes its cost settings. You'll take hashes apart in the password lesson. For now, learn the markers that can appear in field 2 instead of, or in front of, a hash:

- `*` or `!` alone: there's no password at all. Nobody can log in with a password, although root can still switch to this user. Service accounts and new accounts without a password look like this.
- `!` followed by a hash: the password is **locked**. The `!` makes it impossible for any password to match, but removing it restores the old password unchanged. `usermod -L` and `passwd -l` lock an account this way.
- An empty field: no password is needed. Avoid this.

::exercise[locked-account]

`/etc/gshadow` does the same job for groups: it holds group passwords, which are rarely used, and group administrators, which you'll meet in the groups lesson.

## getent and the Name Service Switch

You could read these files with `cat` or `grep`, so why use `getent`? Because programs don't actually read `/etc/passwd`. They ask the C library, and the C library asks whichever sources `/etc/nsswitch.conf` lists for each database. This is the **Name Service Switch** (NSS):

```console verify=output
$ awk '$1 ~ /^(passwd|group|shadow):$/ { print $1, $2 }' /etc/nsswitch.conf
passwd: files
group: files
shadow: files
```

`files` means the files in `/etc`. In this container that's the only source, so `getent` and `grep` agree. In a company network, the same lines might say `files sss` or `files ldap`, and thousands of accounts would exist that appear in no local file. `getent` shows what the system really sees, wherever it came from.

`getent` also looks up numbers, and it tells you when something doesn't exist with exit status 2 and no output:

```console verify=output exit=2
$ getent passwd 65534
nobody:x:65534:65534:nobody:/nonexistent:/usr/sbin/nologin
$ getent group 27
sudo:x:27:
$ getent passwd nosuchuser
```

> [!WARNING]
> Never edit these files with an ordinary editor while the system is in use. A typo in `/etc/passwd` can stop everyone, root included, from logging in. Use the tools from the next lessons, or `vipw` and `vigr`, which lock the files and let you edit a copy safely.

::exercise[uid-owner]

## What you learned

- `/etc/passwd` has seven fields: name, `x`, UID, primary GID, comment, home and shell. It's readable by everyone.
- `/etc/group` lists each group's supplementary members. Primary membership comes from field 4 of the passwd line, and `id` shows both.
- `/etc/shadow`, readable only by root and the `shadow` group, holds the hash and the password-ageing fields. A leading `!` locks a password.
- UID 0 is root, 1–999 are system accounts and 1000 and up are people.
- `getent` asks NSS, the same way programs do, so it sees every account source, not just the files.
