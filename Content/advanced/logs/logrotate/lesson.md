# Log rotation

Log files only ever grow. Left alone, `/var/log/syslog` would eventually fill the disk, and a single 20 GB file is miserable to search. **Log rotation** fixes both problems: at regular intervals the current log is renamed, a fresh one is started, old copies are compressed and the oldest are deleted. On Ubuntu, `logrotate` does this for nearly every log on the system.

## How rotation works

Rotation shifts every copy along by one number:

| Before | After one rotation |
|---|---|
| `app.log` | `app.log.1`, and a new, empty `app.log` |
| `app.log.1` | `app.log.2.gz` |
| `app.log.2.gz` | `app.log.3.gz` |
| `app.log.3.gz` | deleted, if you keep 3 copies |

You can try it straight away. This creates a log and a minimal configuration in a temporary directory, and forces one rotation:

```console verify=output
$ cd "$(mktemp -d)"
$ echo 'first line' > demo.log
$ printf '%s {\n    rotate 2\n    create\n}\n' "$PWD/demo.log" > demo.conf
$ logrotate -f -s state demo.conf
$ ls
demo.conf
demo.log
demo.log.1
state
$ cat demo.log.1
first line
$ wc -c < demo.log
0
```

The old contents moved to `demo.log.1`, and `demo.log` is new and empty. `state` is logrotate's memory, explained below.

## Who runs logrotate

logrotate isn't a daemon. It runs once, does whatever rotation is due, and exits. On Ubuntu 24.04, systemd's `logrotate.timer` starts `logrotate /etc/logrotate.conf` daily. Without systemd, `/etc/cron.daily/logrotate` does the same job: it skips itself when systemd is running, so the two never both rotate.

`/etc/logrotate.conf` sets defaults (on Ubuntu: `weekly`, `rotate 4`, `create`, and `su root adm`) and then includes every file in `/etc/logrotate.d/`, where packages drop their own rules. Here is the one for the files rsyslog writes:

```console verify=output
$ expand -t 4 /etc/logrotate.d/rsyslog
/var/log/syslog
/var/log/mail.log
/var/log/kern.log
/var/log/auth.log
/var/log/user.log
/var/log/cron.log
{
    rotate 4
    weekly
    missingok
    notifempty
    compress
    delaycompress
    sharedscripts
    postrotate
        /usr/lib/rsyslog/rsyslog-rotate
    endscript
}
```

## The directives

A configuration names one or more log files (globs like `/var/log/nginx/*.log` are allowed) followed by a block of directives in braces:

| Directive | Meaning |
|---|---|
| `daily`, `weekly`, `monthly` | How often to rotate. `size 100M` rotates by size instead |
| `rotate 4` | Keep 4 old copies and delete older ones. `rotate 0` keeps none |
| `compress` | gzip the old copies |
| `delaycompress` | Leave the newest old copy (`.1`) uncompressed until the next rotation |
| `missingok` | A missing log is not an error |
| `notifempty` | Don't rotate a log that's empty |
| `create 0640 owner group` | After renaming, create a new empty log with this mode, owner and group |
| `copytruncate` | Instead of renaming, copy the log and then truncate the original to zero |
| `postrotate` … `endscript` | Shell commands to run after rotating, typically to tell the program |
| `sharedscripts` | Run `postrotate` once for all matched files, not once per file |
| `dateext` | Name old copies with a date (`app.log-20261218`) instead of a number |

Why `delaycompress`? Right after rotation, a program may still be finishing a write to the file it had open, now named `.1`. Compressing it at that moment would lose those lines. It also keeps yesterday's log readable with plain `less`.

## Testing a configuration: -d, -f and -s

Three options make logrotate safe to experiment with:

- `-d` (debug) prints what logrotate *would* do, and changes nothing. In logrotate 3.21 it starts with a warning that suggests `-v` instead, because `-d` never rotates anything.
- `-f` (force) rotates now, even if the interval hasn't passed.
- `-s file` uses `file` as the **state file**. logrotate records in it when each log was last rotated, so it can tell whether `daily` or `weekly` is due. The system's state file is `/var/lib/logrotate/status`, which only root may write. With your own state file you can test as an ordinary user, on your own logs.

```bash
logrotate -d -s ~/lessons/logrotate/state ~/lessons/logrotate/app.conf
logrotate -f -s ~/lessons/logrotate/state ~/lessons/logrotate/app.conf
```

In the `-d` output, look for the lines `rotating pattern:`, `considering log` and the decision that follows, for example `log does not need rotating`.

> [!TIP]
> Even with `-f`, `notifempty` is respected: an empty log isn't rotated. That's often the reason a forced rotation seems to do nothing.

::exercise[rotate-app-log]

## create or copytruncate?

This is the part that bites people in production. A program that writes a log usually opens the file once and keeps the **file descriptor**. A descriptor points to the file itself, its inode, not to its name. Renaming the file doesn't change where the program writes:

- With **`create`** (the default), logrotate renames `app.log` to `app.log.1` and creates a new `app.log`. The program happily keeps writing into `app.log.1`, and the new `app.log` stays empty, until the program reopens its log. So `create` needs a `postrotate` script that tells the program to reopen. rsyslog's script, `/usr/lib/rsyslog/rsyslog-rotate`, sends rsyslogd a `HUP`, and nginx's rule runs `invoke-rc.d nginx rotate`, which makes nginx reopen its log files (the nginx documentation's signal for that is `USR1`). Both signals mean "close and reopen your log files".
- With **`copytruncate`**, logrotate copies `app.log` to `app.log.1` and then truncates `app.log` to zero bytes. The inode never changes, so a program that can't reopen its log keeps writing to the right file. The price: lines written between the copy and the truncate are lost. And the program must have opened the file in **append mode**: otherwise it continues at its old offset, and the file fills up with a hole of zero bytes.

Compare the inodes with `ls -i` before and after a rotation to see which one happened:

```bash
ls -li ~/lessons/logrotate/worker/
```

To find out which file a running process really writes to, look at its descriptors:

```bash
ls -l /proc/$(pgrep -f writer.sh)/fd
```

Prefer `create` plus a reopen signal whenever the program supports one, and use `copytruncate` for the programs that don't.

::exercise[busy-writer]

## What you learned

- Rotation renames the log, starts a new one, compresses old copies and deletes the oldest. On Ubuntu, `logrotate.timer` runs it daily.
- Rules live in `/etc/logrotate.conf` and `/etc/logrotate.d/`, using `rotate`, `compress`, `delaycompress`, `missingok`, `notifempty`, `create` and `postrotate`.
- `-d` shows what would happen, `-f` forces a rotation and `-s` chooses the state file, which lets you test safely as yourself.
- Programs keep writing to the inode they opened. `create` needs a reopen signal in `postrotate`, while `copytruncate` keeps the inode but can lose a few lines.
