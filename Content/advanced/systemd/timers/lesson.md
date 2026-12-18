# Scheduling: timers, cron and at

Backups at night, reports every weekday morning, a reminder once next Tuesday: Linux has three schedulers for jobs like these. **systemd timers** are the modern, fully supervised way. **cron** is the classic that every administrator still meets. **at** runs something exactly once. In this lesson you'll use all three and learn when each fits.

## Timer units

A timer is a unit of type `.timer`. When it elapses, it starts another unit, by default the service with the same name: `logrotate.timer` starts `logrotate.service`. The timer only says *when*; the service says *what*. Here's one Ubuntu ships:

```console verify=output
$ systemctl cat logrotate.timer
# /usr/lib/systemd/system/logrotate.timer
[Unit]
Description=Daily rotation of log files
Documentation=man:logrotate(8) man:logrotate.conf(5)

[Timer]
OnCalendar=daily
AccuracySec=1h
Persistent=true

[Install]
WantedBy=timers.target
```

The `[Timer]` section knows two kinds of schedule:

- **Realtime** timers follow the wall clock: `OnCalendar=daily`, or `OnCalendar=Mon..Fri 07:15`.
- **Monotonic** timers count from an event: `OnBootSec=10min` fires ten minutes after boot (in a container, after systemd started), and `OnUnitActiveSec=1h` fires an hour after the service last ran, which makes a repeating interval.

Three more settings matter:

- `Persistent=true` stores the time of the last run on disk. If the machine was off when the timer should have fired, the job runs as soon as the timer starts again. Without it, a missed run is simply skipped. It applies to `OnCalendar=` timers only.
- `AccuracySec=` lets systemd shift the run by up to this much (1 minute by default) so that it can wake the CPU once for several timers. Set `AccuracySec=1s` if you need to the second.
- `RandomizedDelaySec=` adds a random delay, so that a thousand machines don't all hit the same server at 06:00.

The `[Install]` section says `WantedBy=timers.target`: enabling a timer makes it start at boot, and a started (active) timer is one that's counting down. The service it triggers is usually not enabled at all, and is typically `Type=oneshot`: it does its job and exits.

`systemctl list-timers` shows every active timer, when it fires next and when it last ran:

```bash
systemctl list-timers
```

## Calendar expressions

The full form of an `OnCalendar=` expression is

```text
DayOfWeek Year-Month-Day Hour:Minute:Second
```

Any part can be `*` (any value), a list (`1,15`), a range (`Mon..Fri`, `9..17`) or a repetition (`*:0/15`, every 15 minutes from :00). A missing date means every day, missing seconds mean `:00`, and the words `hourly`, `daily`, `weekly` and `monthly` are shorthands. Never guess whether an expression means what you think: `systemd-analyze calendar` parses it, prints the normalised form, and works out when it would next fire:

```console verify=output
$ systemd-analyze calendar --base-time='2026-01-01 00:00' 'Mon..Fri 07:15' | head -n 3
  Original form: Mon..Fri 07:15
Normalized form: Mon..Fri *-*-* 07:15:00
    Next elapse: Thu 2026-01-01 07:15:00 UTC
$ systemd-analyze calendar --base-time='2026-01-01 00:00' weekly | head -n 3
  Original form: weekly
Normalized form: Mon *-*-* 00:00:00
    Next elapse: Mon 2026-01-05 00:00:00 UTC
```

`--base-time` asks "what if it were this moment?", which makes the answer reproducible; without it, the next elapse is computed from now. A mistake is reported instead of guessed at:

```console verify=output exit=1
$ systemd-analyze calendar '25:00'
Failed to parse calendar specification '25:00': Invalid argument
```

> [!TIP]
> You don't need a unit file to try a timer. `sudo systemd-run --on-active=30s /usr/bin/touch /tmp/hello` creates a temporary timer and service that run `touch` in 30 seconds; they disappear afterwards.

::exercise[backup-timer]

## cron

cron is older than systemd and still everywhere. The `cron` daemon wakes up every minute, reads its tables, and runs whatever matches. There are two kinds of table:

- **Per-user crontabs**, edited with `crontab -e` and listed with `crontab -l`. Jobs run as that user. The files live in `/var/spool/cron/crontabs/`, but you never edit them directly: `crontab` checks your syntax before it installs the new table.
- **System crontabs**: `/etc/crontab` and the files in `/etc/cron.d/`. These have an extra field, the user to run as. Packages drop their jobs in `/etc/cron.d/`, and the directories `/etc/cron.daily/`, `/etc/cron.weekly/` and so on hold scripts that `/etc/crontab` runs on schedule.

A crontab line has five time fields, then the command:

```text
# minute  hour  day-of-month  month  day-of-week  command
  15      7     *             *      1-5          /home/learner/lessons/timers/report.sh
```

| Field | Values |
|---|---|
| minute | 0–59 |
| hour | 0–23 |
| day of month | 1–31 |
| month | 1–12 or `jan`–`dec` |
| day of week | 0–7 (0 and 7 are Sunday) or `sun`–`sat` |

Each field accepts `*`, lists (`1,15`), ranges (`1-5`) and steps (`*/10`). A few traps:

- If **both** day fields are restricted, the job runs when **either** matches: `0 9 1 * 1` runs on the 1st of the month *and* every Monday.
- `%` in the command means "new line" to cron; write `\%` for a literal percent sign, as in `date +\%F`.
- cron runs commands with `/bin/sh` and a minimal environment, not your login shell, so use absolute paths.

Right now `learner` has no crontab:

```console verify=output exit=1
$ crontab -l
no crontab for learner
```

`crontab -e` opens your crontab in the editor named by `$VISUAL` or `$EDITOR`, or else the system default (nano in this lab; Ubuntu may first ask you to pick one). Save and quit, and cron uses the new table from the next minute. `crontab -r` deletes the whole crontab without asking, so be careful next to `-e` on the keyboard.

::exercise[learner-crontab]

## at: once, later

Some jobs should run once: "rebuild the index tonight at 23:00". `at` reads commands from standard input and queues them for the `atd` daemon:

```bash
echo /home/learner/lessons/timers/report.sh | at 23:00
at now + 2 hours
```

The second form reads commands from the keyboard; finish with Control-D. `at` understands times such as `09:00 tomorrow`, `noon`, `teatime` (16:00), `now + 30 minutes` and `10am Jul 31`. It prints *warning: commands will be executed using /bin/sh* and the job number. `atq` lists pending jobs (root sees everyone's), `at -c <job>` prints the complete script that will run, including the saved environment and working directory, and `atrm <job>` cancels one.

::exercise[one-off-at]

## Which one to choose?

| | systemd timer | cron | at |
|---|---|---|---|
| Runs | repeatedly | repeatedly | once |
| Defined in | `.timer` + `.service` units | a crontab line | the command's standard input |
| Missed runs while off | caught up with `Persistent=true` | skipped | run when `atd` starts again |
| Logs | the journal, per unit | mail to the user (if configured) | mail to the user |
| Resource limits, `User=`, dependencies | all of systemd's settings | no | no |

New system jobs on a systemd machine are usually timers: you get logs in the journal, `systemctl status` and failure tracking for free. cron is still the simplest way for a user to schedule something personal, and it's what you'll find on many existing servers.

## What you learned

- A `.timer` unit starts a service with the same name; `OnCalendar=` follows the clock, `OnBootSec=`/`OnUnitActiveSec=` count from events, and `Persistent=true` catches up missed runs.
- Enable *and* start a timer (`enable --now`); `systemctl list-timers` shows when it fires next.
- `systemd-analyze calendar` checks a calendar expression and shows its next elapse.
- cron uses five fields (minute, hour, day of month, month, day of week); per-user tables via `crontab -e`, system tables in `/etc/crontab` and `/etc/cron.d/` with a user field.
- `at` runs a job once; `atq`, `at -c` and `atrm` list, show and cancel jobs.
