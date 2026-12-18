# Time, time zones and locales

A server in Brussels serving users in Tokyo has to agree with the rest of the world about what time it is, show times in the right zone, and format dates and numbers the way people expect. Linux separates these concerns cleanly: one clock, a time zone setting that only changes how it's *displayed*, and locales that control language and formats. In this lesson you'll configure each of them.

## Three clocks, one time

There are really three things people mean by "the time":

- The **hardware clock** (RTC, real-time clock) is a battery-powered chip on the mainboard that keeps counting while the computer is off. Linux reads it at boot. It should be kept in UTC.
- The **system clock** is the kernel's count of seconds since 1 January 1970 UTC (the *Unix epoch*). It's always UTC internally; there is no "local" system time.
- The **time zone** is a rule for converting that UTC count into local wall-clock time, including daylight saving changes.

`timedatectl` shows all three:

```bash
timedatectl
```

In this lab you'll see `Time zone: Etc/UTC (UTC, +0000)`, but also `RTC time: n/a` and `NTP service: n/a`. That's the container showing through:

> [!LIMITATION]
> A container shares the kernel, and therefore the system clock, with Docker's Linux VM, and it has no access to a hardware clock. Setting the clock needs the `CAP_SYS_TIME` capability, which this lab doesn't have, so the clock itself can't be changed here, and there's no NTP service to manage. The time zone, on the other hand, is just a file in the container, so you can change it freely.

```console verify=output exit=1
$ sudo date -s '2026-01-01 00:00'
date: cannot set date: Operation not permitted
Thu Jan  1 00:00:00 UTC 2026
```

`date` printed the time it *would* have set, but the kernel refused. On a real server, `sudo timedatectl set-time '2026-01-01 12:00:00'` sets the clock, and `sudo timedatectl set-ntp true` hands the job to a network time service (`systemd-timesyncd` or `chrony`), which is what you want on any machine that stays on.

## The time zone: /etc/localtime

The system time zone is the file `/etc/localtime`, a **symbolic link** into the time zone database in `/usr/share/zoneinfo`:

```console verify=output
$ timedatectl show -p Timezone --value
Etc/UTC
$ readlink /etc/localtime
/usr/share/zoneinfo/Etc/UTC
```

Zone names follow the IANA *Region/City* pattern: `Europe/Brussels`, `America/New_York`, `Asia/Tokyo`. `timedatectl list-timezones` lists all of them. Changing the zone needs root; as an ordinary user you're refused:

```console verify=output exit=1
$ timedatectl set-timezone Europe/Brussels
Failed to set time zone: Access denied
```

With `sudo` it works, and all it does is replace the symlink. The clock doesn't move; only the way it's shown changes:

```console verify=output
$ sudo timedatectl set-timezone Europe/Brussels
$ readlink /etc/localtime
/usr/share/zoneinfo/Europe/Brussels
$ date -d '2026-06-01 12:00 UTC'
Mon Jun  1 14:00:00 CEST 2026
$ sudo timedatectl set-timezone Etc/UTC
```

`date -d` shows a given moment instead of now; noon UTC is 14:00 summer time in Brussels. Ubuntu also keeps an older text file, `/etc/timezone`, which some tools read; `timedatectl` doesn't update it, so trust `/etc/localtime`.

> [!TIP]
> Servers are often left in UTC on purpose: logs from machines around the world line up, and there are no daylight saving jumps in the middle of the night. Convert to local time when you display things, not when you store them.

## The TZ variable

Each program converts UTC to local time when it needs to, and it first looks at the **TZ environment variable**. Only if `TZ` is unset does it use `/etc/localtime`. So you can view any zone without touching the system:

```console verify=output
$ TZ=Asia/Tokyo date -d '2026-06-01 12:00 UTC'
Mon Jun  1 21:00:00 JST 2026
$ TZ=America/New_York date -d '2026-06-01 12:00 UTC'
Mon Jun  1 08:00:00 EDT 2026
$ TZ=Europe/Brussels date -d '2026-01-15 12:00 UTC'
Thu Jan 15 13:00:00 CET 2026
```

Notice Brussels is UTC+1 (CET) in January and UTC+2 (CEST) in June: the zone file knows the daylight saving rules. That's why you set `Europe/Brussels`, not a fixed offset. `export TZ=Asia/Tokyo` in your shell changes only that shell and its children; a common mistake is to set `TZ` and think the system zone has changed.

::exercise[set-timezone]

## Locales

A **locale** bundles the conventions of a language and region: character encoding, date and time formats, number formats, sorting order, currency, paper size and the language of messages. Locale names look like `language_COUNTRY.encoding`, for example `de_DE.UTF-8` (German as used in Germany) or `nl_BE.UTF-8` (Dutch as used in Belgium). `C` (also called `POSIX`) is the minimal built-in locale, and `C.UTF-8` is the same with UTF-8 characters.

`locale` shows the current settings and `locale -a` the locales that are actually available:

```console verify=output
$ locale -a
C
C.utf8
POSIX
$ locale
LANG=C.UTF-8
LANGUAGE=
LC_CTYPE="C.UTF-8"
LC_NUMERIC="C.UTF-8"
LC_TIME="C.UTF-8"
LC_COLLATE="C.UTF-8"
LC_MONETARY="C.UTF-8"
LC_MESSAGES="C.UTF-8"
LC_PAPER="C.UTF-8"
LC_NAME="C.UTF-8"
LC_ADDRESS="C.UTF-8"
LC_TELEPHONE="C.UTF-8"
LC_MEASUREMENT="C.UTF-8"
LC_IDENTIFICATION="C.UTF-8"
LC_ALL=
```

Each `LC_*` line is a **category**: `LC_TIME` for dates, `LC_NUMERIC` for decimal points, `LC_COLLATE` for sorting, `LC_MESSAGES` for the language of messages, and so on.

## Generating locales: locale-gen

Ubuntu installs locale *sources* for hundreds of locales but compiles only the ones you select, because compiled locales are large. The list of selected locales is `/etc/locale.gen`, in which everything is commented out here, and `locale-gen` compiles the selected ones into `/usr/lib/locale/locale-archive`. Ubuntu's `locale-gen` also accepts locale names, which it uncomments in `/etc/locale.gen` and compiles in one go:

```console verify=output
$ sudo locale-gen fr_FR.UTF-8 nl_BE.UTF-8
Generating locales (this might take a while)...
  fr_FR.UTF-8... done
  nl_BE.UTF-8... done
Generation complete.
$ grep -E '^(fr_FR|nl_BE)' /etc/locale.gen
fr_FR.UTF-8 UTF-8
nl_BE.UTF-8 UTF-8
```

Run with no names, `locale-gen` rebuilds everything selected in `/etc/locale.gen` from scratch. Using a locale that hasn't been generated fails quietly: the program falls back to `C`, sometimes after a warning such as *setlocale: LC_ALL: cannot change locale*.

::exercise[generate-locale]

## LANG, LC_* and LC_ALL

Three kinds of variable decide which locale a program uses, and the order matters. For each category, the C library takes:

1. `LC_ALL`, if it's set: it overrides everything;
2. otherwise the category's own variable, such as `LC_TIME`;
3. otherwise `LANG`, the general default.

Watch the date format change as you layer them:

```console verify=output
$ LC_TIME=fr_FR.UTF-8 date -d '2026-06-01 12:00'
lun. 01 juin 2026 12:00:00 UTC
$ LANG=fr_FR.UTF-8 LC_TIME=nl_BE.UTF-8 date -d '2026-06-01 12:00'
ma 01 jun 2026 12:00:00 UTC
$ LC_ALL=C.UTF-8 LANG=fr_FR.UTF-8 LC_TIME=nl_BE.UTF-8 date -d '2026-06-01 12:00'
Mon Jun  1 12:00:00 UTC 2026
$ LANG=fr_FR.UTF-8 LC_TIME=nl_BE.UTF-8 locale | grep -E '^(LANG|LC_NUMERIC|LC_TIME)='
LANG=fr_FR.UTF-8
LC_NUMERIC="fr_FR.UTF-8"
LC_TIME=nl_BE.UTF-8
```

In `locale`'s output, a value in quotes was derived (here from `LANG`), and a value without quotes was set explicitly. The usual setup is `LANG` for everything plus the odd `LC_*` override, for example English messages with Belgian date formats. Leave `LC_ALL` for one-off commands: `LC_ALL=C sort` gives byte-order sorting in a script, regardless of the user's settings.

> [!NOTE]
> Messages stay in English here even with `LANG=fr_FR.UTF-8`, because the translations (Ubuntu's `language-pack-*` packages) aren't installed in this image. The formats in `LC_TIME` and friends come with the locale itself.

## The system default: /etc/default/locale

The system-wide default is `/etc/default/locale`:

```console verify=output
$ cat /etc/default/locale
LANG=C.UTF-8
```

`sudo update-locale LANG=en_GB.UTF-8` (or `sudo localectl set-locale LANG=en_GB.UTF-8`) writes it. `update-locale` refuses a locale that hasn't been generated (*invalid locale settings*); `localectl` writes whatever you give it, so generate first. The file isn't read by your shell: PAM's `pam_env` module loads it at **login**, for `login`, `ssh`, `su -`, `sudo -i` and cron jobs. A change therefore reaches new logins only. This lab's terminal is started by `docker exec`, which doesn't go through PAM at all, so it keeps the `LANG=C.UTF-8` from the image; to try a new setting in the current shell, `export LANG=…` yourself.

::exercise[system-locale]

## What you learned

- The system clock counts UTC; the RTC keeps time while the machine is off; the time zone only changes how time is displayed.
- `/etc/localtime` is a symlink into `/usr/share/zoneinfo`, set with `sudo timedatectl set-timezone Region/City`; `TZ=` overrides it per process.
- `locale-gen` compiles the locales selected in `/etc/locale.gen`; `locale -a` lists what's available.
- For each category, `LC_ALL` beats `LC_*`, which beats `LANG`.
- `/etc/default/locale` sets the default for new logins, via PAM; `update-locale` or `localectl set-locale` writes it.
