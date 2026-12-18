# Auditing logins and privileges

After hardening comes watching. Linux records who logged in, who failed to, and what was done with sudo, in a handful of binary databases and text logs. Reading them is how you notice a password-guessing run, a break-in that worked, or a colleague's "temporary" root access that was used for something else. In this lesson you'll read real records that your container generated, find a compromised account and follow a sudo trail.

## Where the records come from

Containers don't have people logging in at a console, so this lesson made some real traffic for you. Its setup started two daemons:

- **rsyslogd**, the system logger. Ubuntu's `/etc/rsyslog.d/50-default.conf` sends the `auth` and `authpriv` facilities, where PAM, sshd, su and sudo report, to `/var/log/auth.log`. Start it yourself with `sudo rsyslogd` if it isn't running; it complains that it can't read the kernel log, which is expected in a container.
- **sshd**, the SSH server. The setup then logged in over the loopback interface, which covers the whole `127.0.0.0/8` range, so different "machines" could be simulated with addresses such as `127.0.0.1` and `127.0.0.66`.

Every line you'll read below was written by the real programs, not typed in by hand.

## The login databases

Four files under `/var/log` are binary databases. Don't open them with `cat`; each has its reader:

| File | Reader | Contents |
|---|---|---|
| `/var/log/wtmp` | `last` | every login and logout, newest first |
| `/var/log/btmp` | `sudo lastb` | failed login attempts (readable only by root and group `utmp`) |
| `/var/log/lastlog` | `lastlog` | each account's most recent login |
| `/var/log/faillog` | `faillog` | failure counters per account |

```bash
last
sudo lastb
lastlog -u sec-dana
```

`last` shows user, terminal, source address and time span. Here you'll see `gone - no logout` for a session that ended: the logout record is missing because this container has no `/run/utmp`, the database of *current* sessions, so `who` and `w` show nobody either. `lastb` shows every failed attempt from the SSH run, including names that don't exist on the system, such as `admin` and `oracle`, which is the classic fingerprint of an automated scan. The "Port" column there reads `ssh:notty`: the attempts never got as far as a terminal. `lastlog` prints `**Never logged in**` for accounts that never had a terminal session.

Note that sshd only writes `wtmp` and `lastlog` entries for sessions with a terminal. A command run without one, like `ssh host true`, appears in `auth.log` but not in `last`.

`faillog` stays empty here, and on most modern systems:

```console verify=output
$ faillog -u sec-dana
Login       Failures Maximum Latest                   On

sec-dana        0        0   01/01/70 00:00:00 +0000
```

Its counters are filled in by `login`, the console login program (`FAILLOG_ENAB` in `/etc/login.defs`), not by sshd or PAM in general. The modern way to count failures and lock accounts after too many is the PAM module **pam_faillock**. Ubuntu ships it, with its settings in `/etc/security/faillock.conf`, but doesn't enable it:

```console verify=output exit=1
$ grep -c pam_faillock /etc/pam.d/common-auth
0
```

When it is enabled, `sudo faillock --user name` shows the recorded failures and `--reset` clears them.

## Reading auth.log

`/var/log/auth.log` is plain text, one event per line: a timestamp, the host name, the program with its process ID, and the message. It belongs to group `adm`, so read it with `sudo` (or join `adm`). These are the sshd messages to know:

| Message | Meaning |
|---|---|
| `Invalid user admin from 127.0.0.66` | someone tried a name that doesn't exist |
| `Failed password for sec-eli from …` | a real account, wrong password |
| `Failed password for invalid user oracle from …` | a wrong password for a non-existent name |
| `Accepted password for sec-dana from …` | a **successful** password login |
| `Accepted publickey for …` | a successful key login |
| `Connection closed by authenticating user … [preauth]` | gave up or was cut off before logging in |

Counting is the first tool of log analysis. Which non-existent names were tried?

```console verify=output
$ sudo awk '$4 == "Invalid" && $5 == "user" { print $6 }' /var/log/auth.log | sort | uniq -c
      1 admin
      1 oracle
      1 test
```

And where do the failed passwords come from? In each `Failed password` line, the address is the fourth field from the end (`… from ADDRESS port N ssh2`):

```console verify=output
$ sudo awk '$4 == "Failed" && $5 == "password" { print $(NF - 3) }' /var/log/auth.log | sort | uniq -c
      8 127.0.0.66
```

### What an attack looks like

- **A scan:** many `Invalid user` lines for common names (`admin`, `test`, `oracle`, `ubuntu`) from one address, often within seconds.
- **Password guessing against real accounts:** repeated `Failed password for <real user>` from the same address.
- **A break-in:** an `Accepted password` from the **same address that was failing a moment ago**. That's the line that matters: failures alone only show that someone tried.

`grep` puts the two together quickly:

```bash
sudo grep -E 'Failed password|Accepted' /var/log/auth.log
```

When you find a compromised account, **lock** it rather than deleting it, so its files and records stay available for the investigation. `usermod -L` locks the password, but a locked password doesn't stop SSH **key** logins. `usermod -e 1` also expires the account (day 1 of the Unix epoch, 2 January 1970), and PAM refuses expired accounts whatever the method:

```bash
sudo usermod -L -e 1 sec-dana
```

Undo both with `sudo usermod -U sec-dana` and `sudo chage -E -1 sec-dana`.

::exercise[lock-the-breach]

## Following the sudo trail

Every `sudo` call is logged through syslog (facility `authpriv`), so it lands in `auth.log` too:

```text
sudo:  sec-gus : PWD=/home/sec-gus ; USER=root ; COMMAND=/usr/bin/ls /root
```

The line says **who** ran it (`sec-gus`), **where** (`PWD`), **as whom** (`USER=root`) and **exactly what**, with the full path and arguments. A user without rights shows up as `user NOT in sudoers`, followed by the command they tried. List one user's sudo history with:

```bash
sudo grep 'sudo: *sec-gus :' /var/log/auth.log
```

Two `Defaults` settings in sudoers make the trail better: `Defaults logfile=/var/log/sudo.log` writes a separate sudo log, and `Defaults log_output` records the full output of every command (replayable with `sudoreplay`). The log only shows what was *asked for*, though: once someone has run `sudo bash`, the commands typed inside that shell are no longer logged individually. That's one more reason to grant specific commands instead of `ALL`.

> [!LIMITATION]
> On a normal Ubuntu server, systemd's journal holds the same events, and `journalctl _COMM=sudo` or `journalctl -u ssh` filters them. This container has no systemd, so the journal is empty and rsyslog's text files are the route that works.

```console verify=output
$ journalctl _COMM=sudo
No journal files were found.
-- No entries --
```

::exercise[sudo-trail]

## What you learned

- `last`, `lastb` and `lastlog` read the binary `wtmp`, `btmp` and `lastlog` databases; `faillog` stays empty unless `login` feeds it, and `pam_faillock` is the modern failure counter.
- `/var/log/auth.log` records sshd, su, sudo and PAM events; `awk`, `sort` and `uniq -c` turn it into counts per name and address.
- A break-in looks like failures followed by an `Accepted` line from the same address. Lock the account (`usermod -L -e 1`) and keep the evidence.
- sudo logs who ran what, as whom and where; read the `COMMAND=` entries to see what was done with root rights.
