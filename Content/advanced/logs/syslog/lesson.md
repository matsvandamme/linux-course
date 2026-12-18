# Log files and syslog

When something goes wrong on a Linux server, the first question is always "what do the logs say?". In this lesson you'll learn where Ubuntu keeps its log files, how the classic **syslog** system decides which message goes into which file, and how to send and route messages yourself.

## Where logs live: /var/log

By convention, logs live under `/var/log`. On Ubuntu 24.04 the important ones are:

| Path | What's in it |
|---|---|
| `/var/log/syslog` | Almost everything that goes through syslog: the catch-all |
| `/var/log/auth.log` | Logins, `sudo`, SSH and other authentication events |
| `/var/log/kern.log` | Messages from the kernel |
| `/var/log/dpkg.log` | Every package install, upgrade and removal by `dpkg` |
| `/var/log/apt/` | `history.log` (which `apt` commands ran) and `term.log` (their full output) |
| `/var/log/nginx/`, … | Services that write their own logs get their own directory |
| `/var/log/journal/` | systemd's binary journal, the topic of the next lesson |

```console verify=output
$ ls /var/log/apt
eipp.log.xz
history.log
term.log
```

Logs often contain sensitive details, so many are not world-readable:

```console verify=output
$ stat -c '%U:%G %a' /var/log/syslog
syslog:adm 640
```

The owner is the `syslog` user, which writes the file. Members of the group `adm` may read it, and everyone else may not. So either use `sudo`, as in `sudo tail /var/log/syslog`, or, on a real server, add trusted admins to the `adm` group.

## The syslog model: facility and severity

Syslog is a decades-old convention that every Unix program can use: send a short text message to a central logging daemon and let *it* decide where the message goes. Each message carries two labels, standardised in RFC 5424:

- the **facility**, meaning which part of the system the message comes from;
- the **severity**, meaning how important it is.

| Code | Severity | Meaning |
|---|---|---|
| 0 | `emerg` | System is unusable |
| 1 | `alert` | Action must be taken immediately |
| 2 | `crit` | Critical conditions |
| 3 | `err` | Error conditions |
| 4 | `warning` | Warning conditions |
| 5 | `notice` | Normal but significant condition |
| 6 | `info` | Informational messages |
| 7 | `debug` | Debug-level messages |

Lower numbers are **more** severe. Common facilities are `kern` (the kernel), `user` (ordinary programs, the default), `mail`, `daemon`, `auth` and `authpriv` (security and authorisation), `cron`, `syslog` (the logging daemon itself) and `local0` to `local7`, which are left free for your own applications. On the wire, both labels are packed into one number, the *priority*: facility × 8 + severity. `local0` is facility 16, so `local0.warning` is 16 × 8 + 4 = 132.

## rsyslogd, the daemon

On Ubuntu the syslog daemon is **rsyslogd**. Programs write their messages to the Unix socket `/dev/log`, and rsyslogd reads them, applies its rules and writes them to files:

```console verify=output
$ stat -c '%F %a' /dev/log
socket 666
$ ps -o user=,comm= -C rsyslogd
syslog   rsyslogd
```

The socket is writable by everyone, so any program may log. rsyslogd starts as root, then drops its privileges to the `syslog` user, which is why it owns the files it writes.

On a normal Ubuntu system, systemd starts rsyslogd at boot. This lab has no systemd, so the lesson's setup started it directly, the way you'd start it by hand:

```bash
sudo rsyslogd
```

It moves itself into the background and records its PID in `/run/rsyslogd.pid`. If you run it while it's already running, it refuses with `pidfile '/run/rsyslogd.pid' and pid … already exist`.

> [!LIMITATION]
> Reading the kernel's log buffer needs the `CAP_SYSLOG` capability, which this container doesn't have. That's why `sudo rsyslogd` prints `imklog: cannot open kernel log (/proc/kmsg): Operation not permitted`, why `dmesg` fails here, and why no `/var/log/kern.log` appears. On a real machine, kernel messages arrive with facility `kern`.

## Sending messages: logger

`logger` is the command-line way to write to syslog, handy in shell scripts and cron jobs. Its main options are:

- `-p facility.severity` sets the priority. The default is `user.notice`.
- `-t tag` sets the tag, the name shown before the message. The default is your user name.
- `-i` adds logger's PID to the tag, as in `backup[1234]:`.
- `-s` also prints the message to standard error.

The lines in `/var/log/syslog` don't show the facility or severity, only the time, host, tag and message. To let you see them, this lesson's setup added a small rule that writes every message, except the private authentication ones, to `/var/log/logs-course-priorities.log` with its `facility.severity` in front. That file is world-readable, so you don't need `sudo` for it:

```console verify=output
$ logger -t demo -p local0.warning 'Disk almost full'
$ logger -t demo2 'No priority given'
$ sleep 1
$ grep -E '^[a-z0-9]+\.[a-z]+ demo2?:' /var/log/logs-course-priorities.log
local0.warning demo: Disk almost full
user.notice demo2: No priority given
```

The `sleep 1` gives rsyslogd a moment: logging is asynchronous, so a message can take a fraction of a second to reach the file. The same messages are in `/var/log/syslog` too, with a timestamp, for example `2026-12-18T03:29:43.422817+00:00 linuxcourse demo: Disk almost full`. Look with `sudo tail /var/log/syslog`.

::exercise[log-a-warning]

## Rules: selectors and actions

rsyslogd reads `/etc/rsyslog.conf`, which sets global options and then includes every `/etc/rsyslog.d/*.conf` file in alphabetical order. The global part on Ubuntu sets, among other things, who owns new log files (`$FileOwner syslog`, `$FileGroup adm`, `$FileCreateMode 0640`) and the privilege drop (`$PrivDropToUser syslog`). Ubuntu's routing rules are in `/etc/rsyslog.d/50-default.conf`:

```console verify=output
$ awk 'NF && !/^#/ { print $1, $2 }' /etc/rsyslog.d/50-default.conf
auth,authpriv.* /var/log/auth.log
*.*;auth,authpriv.none -/var/log/syslog
kern.* -/var/log/kern.log
mail.* -/var/log/mail.log
mail.err /var/log/mail.err
*.emerg :omusrmsg:*
```

Each rule is a **selector**, whitespace, then an **action**. A selector is `facility.severity`, and it means *this severity or anything more severe*:

| Selector | Matches |
|---|---|
| `mail.err` | `mail` messages at `err`, `crit`, `alert` or `emerg` |
| `kern.*` | every `kern` message |
| `auth,authpriv.*` | both facilities, any severity (a comma joins facilities) |
| `*.*;auth,authpriv.none` | everything, then (after `;`) `none` of auth and authpriv |
| `local3.=info` | `local3` at exactly `info` (an rsyslog extension) |
| `local3.*;local3.!err` | `local3` below `err`: `!` removes `err` and everything more severe |

So `/var/log/syslog` gets everything except authentication messages, which go only to `auth.log` because they may contain secrets. A single message can match several rules and be written to several files. The action is usually a file path. The leading `-` is an old marker meaning "don't sync the file after every line"; modern rsyslog doesn't sync by default anyway. `:omusrmsg:*` writes emergencies to every logged-in user's terminal.

The course's own rule uses rsyslog's newer syntax, RainerScript, with a template that chooses the line format:

```text
template(name="LogsCoursePriority" type="string" string="%syslogfacility-text%.%syslogseverity-text% %syslogtag%%msg%\n")
*.*;auth,authpriv.none action(type="omfile" file="/var/log/logs-course-priorities.log" template="LogsCoursePriority" fileCreateMode="0644")
```

Both syntaxes can be mixed freely, and the one-line form is still the most common in drop-ins.

## Changing the configuration safely

To add a rule, don't edit Ubuntu's files. Put a new file in `/etc/rsyslog.d/` whose name ends in `.conf`. Then:

1. **Validate** the whole configuration. `-N1` runs a check without starting the daemon, and it names any line it doesn't understand:

   ```bash
   sudo rsyslogd -N1
   ```

2. **Restart** rsyslogd, because it reads its configuration only at start-up. Without systemd, stop it, wait until it has gone, then start it again:

   ```bash
   sudo pkill -x rsyslogd
   while pgrep -x rsyslogd >/dev/null; do sleep 0.2; done
   sudo rsyslogd
   ```

   On a systemd machine, that's `sudo systemctl restart rsyslog`.

> [!WARNING]
> `kill -HUP` does **not** reload rsyslogd's configuration. It only makes rsyslogd close and reopen its log files. That's exactly what log rotation needs, as you'll see in the *Log rotation* lesson, but a common mistake is to send HUP after editing a rule and then wonder why nothing changed.

One more trap: a missing file isn't an error. If your new file doesn't appear, either no matching message has arrived yet, or rsyslogd hasn't loaded your rule. Send a test message with `logger -p` to find out.

::exercise[route-local5]

## What you learned

- Logs live in `/var/log`: `syslog`, `auth.log`, `kern.log`, `dpkg.log` and `apt/`, mostly readable only by root and the `adm` group.
- Every syslog message has a facility and a severity from 0 (`emerg`) to 7 (`debug`), and `logger -p facility.severity -t tag` sends one.
- rsyslogd reads `/dev/log` and routes messages with `facility.severity` selectors, where a severity also matches everything more severe.
- Add rules as drop-ins in `/etc/rsyslog.d/`, check them with `rsyslogd -N1`, and restart the daemon: HUP only reopens files.
