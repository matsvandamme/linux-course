# The journal

On a systemd machine, there's a second logging system next to syslog: the **journal**, kept by `systemd-journald`. It collects the output of every service, stores each message with a rich set of searchable fields, and comes with one powerful tool to query it all: `journalctl`. This lesson runs in a lab where systemd is PID 1, just like on a real server.

## What journald collects

`systemd-journald` gathers log messages from several places:

- everything services print on **standard output and standard error**, so a service doesn't need to know about logging at all;
- the classic **syslog socket**: on a systemd system `/dev/log` belongs to journald;
- its own native API, the kernel log and systemd's messages about units starting and stopping.

```console verify=output
$ readlink /dev/log
/run/systemd/journal/dev-log
```

So `logger` from the last lesson now writes to journald. Ubuntu still runs rsyslog too: a setting shipped with the rsyslog package (`ForwardToSyslog=yes` in `/usr/lib/systemd/journald.conf.d/syslog.conf`) makes journald pass every message on, so `/var/log/syslog` keeps working as before.

Unlike text files, the journal is **binary**: indexed files under `/var/log/journal/` that you read with `journalctl`, not `cat`. In exchange, every entry is a set of fields, and you can filter on any of them quickly.

## Permission to read

Run `journalctl` as yourself and it refuses with `No journal files were opened due to insufficient permissions.` Ordinary users may only read their own user journal. Only root and members of the groups `systemd-journal`, `adm` and `wheel` may read the system journal. In this course you use `sudo`. On a real server, adding an admin to `systemd-journal` gives read access without full root powers.

## Looking around

With no options, `sudo journalctl` shows the whole journal, oldest first, in a pager (`less`). These options are the everyday ones:

| Option | Effect |
|---|---|
| `-e` | Jump to the end of the pager |
| `-n 20` | Only the last 20 entries |
| `-r` | Newest first |
| `-f` | Follow: keep printing new entries as they arrive, like `tail -f`; stop with Control-C |
| `--no-pager` | Print straight to the terminal |
| `-b` | Only the current boot; `-b -1` is the boot before, and `--list-boots` lists them |
| `--since`, `--until` | A time window: `--since "2026-12-18 09:00"`, `--since "1 hour ago"`, `--since today` |

```bash
sudo journalctl -b -e
sudo journalctl --since "10 min ago" --no-pager
sudo journalctl -f
```

The last one keeps waiting for new entries until you press Control-C. To see a message of your own arrive, run `logger hello` first, then `sudo journalctl -n 3`.

## Filtering by priority

journald uses the same eight severity levels as syslog, from `0`/`emerg` to `7`/`debug`. `-p` shows a level **and everything more severe**, and `-p FROM..TO` shows a range:

```bash
sudo journalctl -p err -b
sudo journalctl -p warning..err
```

The lesson's setup ran a demo service, `logs-backup.service`, which failed. Here are its error-level entries:

```console verify=output
$ sudo journalctl -u logs-backup.service -p err -o cat
Cannot copy /srv/data/app.db: Permission denied
Failed to start logs-backup.service - Nightly backup (Logs lesson demo).
```

The first line came from the service itself, and the second from systemd about the service.

## Fields and matches

Each entry is a list of `FIELD=value` pairs. `-o verbose` shows them all, and `-o json` shows them as JSON, which `jq` can pick apart:

```console verify=output
$ sudo journalctl _SYSTEMD_UNIT=logs-backup.service PRIORITY=3 -o json | jq '{MESSAGE, PRIORITY, SYSLOG_IDENTIFIER, _COMM, _SYSTEMD_UNIT, _TRANSPORT}'
{
  "MESSAGE": "Cannot copy /srv/data/app.db: Permission denied",
  "PRIORITY": "3",
  "SYSLOG_IDENTIFIER": "backup",
  "_COMM": "bash",
  "_SYSTEMD_UNIT": "logs-backup.service",
  "_TRANSPORT": "stdout"
}
```

There are two kinds of fields:

- Fields **without** a leading underscore, such as `MESSAGE`, `PRIORITY` and `SYSLOG_IDENTIFIER`, are supplied by the program. Any program can claim any identifier.
- Fields **with** a leading underscore, such as `_PID`, `_UID`, `_COMM` (the process name) and `_SYSTEMD_UNIT`, are added by journald itself from what the kernel tells it. A program can't fake them, which makes them trustworthy.

You filter by writing `FIELD=value` on the command line, as above. Matches on different fields must all be true. Two matches on the same field mean "either". Some fields have shortcuts: `-t` for `SYSLOG_IDENTIFIER` and `-p` for priorities. `-u unit` is more than `_SYSTEMD_UNIT=`: it also matches systemd's own messages *about* the unit, which is why `-u logs-backup.service -p err` above showed two lines but the `_SYSTEMD_UNIT=` match only one. Useful examples:

```bash
sudo journalctl _PID=1234
sudo journalctl _COMM=sshd
sudo journalctl -t sensord
```

To discover which values a field takes, use `-F`:

```console verify=output
$ sudo journalctl -F _SYSTEMD_UNIT | grep '^logs-' | sort
logs-backup.service
logs-sensor-east.service
logs-sensor-north.service
logs-sensor-south.service
```

> [!TIP]
> The short output prints the `SYSLOG_IDENTIFIER`, which a program chooses. When several programs share a name, `-o with-unit` prints the unit instead.

::exercise[find-the-culprit]

## Units and output formats

`-u unit` shows everything a service logged **plus** what systemd logged about it: starting, exit codes and failures. That's usually exactly what you want when a service misbehaves. A service doesn't need to call syslog for any of this: journald captures its standard output. The demo service simply `echo`es its lines, and a prefix like `<3>` at the start of a line sets that line's priority (here, `err`), a feature of systemd's `SyslogLevelPrefix=`.

`-o` chooses the output format:

| Format | Shows |
|---|---|
| `short` | The default: syslog-style lines with time, host, identifier and PID |
| `short-iso` | The same with ISO 8601 timestamps |
| `cat` | Only the message text |
| `with-unit` | Like `short`, with the unit name instead of the identifier |
| `verbose` | Every field of every entry |
| `json` | One JSON object per line, ideal for scripts and `jq` |
| `json-pretty` | The same, indented for humans |

```console verify=output
$ sudo journalctl -u logs-backup.service -p warning -o cat
Only 9% free space left on /backup
Cannot copy /srv/data/app.db: Permission denied
logs-backup.service: Failed with result 'exit-code'.
Failed to start logs-backup.service - Nightly backup (Logs lesson demo).
```

The `info` and `notice` lines (`Backup of /srv/data started`, `Found 1532 files to copy`) are filtered out. Drop `-p warning` to see them.

> [!NOTE]
> If you use Reset Lesson, the demo service runs again and you'll see each line twice. The journal is append-only: you can't delete single entries, only whole old files.

::exercise[export-warnings]

## Where the journal is stored

journald's settings live in `/etc/systemd/journald.conf` and drop-ins in `/etc/systemd/journald.conf.d/`. The most important one is `Storage=`:

| Value | Meaning |
|---|---|
| `volatile` | Keep the journal in memory only, under `/run/log/journal`. It's lost at reboot. |
| `persistent` | Keep it on disk under `/var/log/journal`, creating the directory if needed. |
| `auto` | Persistent if `/var/log/journal` exists, volatile otherwise. |
| `none` | Store nothing, but still forward messages, for example to syslog. |

On Ubuntu 24.04 the default is `auto` and `/var/log/journal` exists, so the journal survives reboots. Its files sit in a directory named after the machine ID (`/etc/machine-id`). journald caps the journal's size itself: by default `SystemMaxUse=` is 10% of the file system, at most 4G. To see and trim the usage:

```bash
sudo journalctl --disk-usage
sudo journalctl --vacuum-size=200M
```

`--vacuum-size` and `--vacuum-time` remove the oldest **archived** journal files, never the active one.

## What you learned

- journald collects services' output, syslog messages and systemd's own messages into an indexed, binary journal, and Ubuntu forwards it all to rsyslog too.
- Reading the system journal needs root or the `systemd-journal`/`adm` group.
- `-u`, `-p`, `-b`, `--since` and `FIELD=value` matches filter, and underscore fields such as `_PID` and `_SYSTEMD_UNIT` are trustworthy.
- `-o cat`, `-o json` and `-o verbose` change the output. `--disk-usage` and `Storage=` control the space and persistence.
