# Querying installed packages

`apt` is how you change what's installed. To find out what *is* installed, you ask `dpkg`, which keeps a record of every package and every file it put on disk. In this lesson you'll read that record, trace a file back to its package, and use `apt-mark` to tell `apt` which packages to keep, and which to leave alone during upgrades.

## The dpkg database

`dpkg` stores the state of every package it knows in one plain text file, `/var/lib/dpkg/status`, one paragraph per package. The paragraph for `sl`, which this lesson's setup installed, starts like this:

```console verify=output
$ grep -A1 '^Package: sl$' /var/lib/dpkg/status
Package: sl
Status: install ok installed
```

The `Status` line holds three words: what you asked for (`install`), an error flag (`ok`) and what the package actually is (`installed`). You read this file through `dpkg`'s query tool, `dpkg-query`, rather than editing it. `dpkg -l`, `dpkg -L` and `dpkg -S` are shortcuts that `dpkg` passes on to `dpkg-query`.

## Listing packages: dpkg -l

`dpkg -l` lists packages, one per line, with their version, architecture and a short description. Give it a name or a quoted pattern, such as `dpkg -l 'libc6*'`, to list fewer:

```bash
dpkg -l
dpkg -l sl
```

The first lines are a legend for the two-letter code at the start of each line:

```console verify=output
$ dpkg -l | head -3
Desired=Unknown/Install/Remove/Purge/Hold
| Status=Not/Inst/Conf-files/Unpacked/halF-conf/Half-inst/trig-aWait/Trig-pend
|/ Err?=(none)/Reinst-required (Status,Err: uppercase=bad)
```

The first letter is the **desired** state, the second the **actual** status, and an optional third letter flags an error. The combinations you'll meet most:

| Code | Meaning |
|---|---|
| `ii` | Desired *install*, status *installed*: a normal, working package. |
| `rc` | Desired *remove*, status *config-files*: removed, but its conffiles are still on disk. `apt purge` clears it. |
| `hi` | Desired *hold*, status *installed*: installed and on hold, so upgrades skip it. |
| `un` | Desired *unknown*, status *not installed*: `dpkg` knows the name, but it was never installed or has been purged. |
| `iU`, `iF` | Unpacked or half-configured: an installation didn't finish, for example because a dependency was missing. `sudo apt --fix-broken install` fetches what's missing and completes it. |

The version column changes with every update, so in scripts ask `dpkg-query` for exactly the fields you want with `-W` (show) and `-f` (format):

```console verify=output
$ dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' bash sl
ii  bash
ii  sl
```

> [!TIP]
> `apt list --installed` shows installed packages too, in `apt`'s own format, and marks the ones that were installed automatically.

## Which files? dpkg -L

`dpkg -L` lists every file and directory a package installed:

```bash
dpkg -L sl
```

That list explains why `sl` wasn't found on your `PATH` either: its program is `/usr/games/sl`, and the rest are its documentation and manual pages. When you're looking for a package's configuration or documentation, `dpkg -L` with `grep` is the fastest way:

```console verify=output
$ dpkg -L sl | grep games/
/usr/games/sl
```

## Which package? dpkg -S

`dpkg -S` goes the other way: give it a path and it tells you which package owns it.

```console verify=output exit=1
$ dpkg -S /usr/bin/ls
coreutils: /usr/bin/ls
$ readlink -f /bin/ls
/usr/bin/ls
$ dpkg -S /bin/ls
dpkg-query: no path found matching pattern /bin/ls
```

Why does the second search fail? Since Ubuntu merged `/bin` into `/usr/bin`, `/bin` is a symbolic link to `usr/bin`, so `/bin/ls` and `/usr/bin/ls` are the same file. But `dpkg` matches the *path* recorded in its database, and the package recorded `/usr/bin/ls`. When `dpkg -S` finds nothing, resolve the real path with `readlink -f` and ask again. For the same reason, `dpkg -S` can't find files that a program creates at run time, or symbolic links managed by the *alternatives* system, such as `/usr/bin/nc`.

`dpkg -S` also accepts part of a path, and then lists every recorded path that contains it: `dpkg -S bin/ls` finds every program whose name starts with `ls` in a `bin` or `sbin` directory, and the packages they belong to.

::exercise[who-owns]

## Versions and sources: apt-cache policy

`dpkg` only knows what's installed. To compare that with what the repositories offer, use `apt-cache policy` (or `apt policy`):

```bash
apt-cache policy sl
```

The answer has three parts:

- `Installed:` the version you have, or `(none)`;
- `Candidate:` the version `apt install` or `apt upgrade` would choose;
- the `Version table`, with every version `apt` knows. `***` marks the installed one, and under each version are the places it can come from, each with a **priority** number. `/var/lib/dpkg/status` stands for the copy that's installed.

When `Installed` and `Candidate` differ, an upgrade is waiting. Without arguments, `apt-cache policy` lists the configured repositories and their priorities, which you'll read in the next lesson.

## Manual and automatic: apt-mark

`apt` marks every package it installs as either:

- **manual**: you asked for it by name;
- **auto**: it came in only as a dependency of something else.

`apt autoremove` only ever removes **auto** packages that nothing installed depends on any more. This lesson's setup installed `cowsay` and removed it again, which left its dependency `libtext-charwidth-perl` behind as such an orphan:

```console verify=output
$ apt-mark showmanual sl
sl
$ apt-mark showauto libtext-charwidth-perl
libtext-charwidth-perl
```

Without package names, `apt-mark showmanual` and `apt-mark showauto` list every package with that mark. To change a mark, use `sudo apt-mark manual <package>` or `sudo apt-mark auto <package>`. Marking a package manual is how you say "I want this, keep it even if nothing needs it"; marking a dependency auto lets `autoremove` tidy it away later.

::exercise[keep-dependency]

## Holding a package back

Sometimes you need a package to stay at the version you have, for example while you test a new release elsewhere. Put it **on hold**:

```bash
sudo apt-mark hold sl
apt-mark showhold
sudo apt-mark unhold sl
```

A hold prevents the package from being automatically installed, upgraded or removed: `apt upgrade` leaves it at its current version, and `dpkg -l` shows `hi` instead of `ii`. Unlike the manual and auto marks, which `apt` keeps in its own file, `/var/lib/apt/extended_states`, a hold is stored in the `dpkg` database as the package's *desired* state.

> [!WARNING]
> A forgotten hold means a package silently stops receiving security updates. Check `apt-mark showhold` now and then, and remove holds you no longer need.

::exercise[hold-package]

## What you learned

- `dpkg` keeps its database in `/var/lib/dpkg/status`; `dpkg -l` shows each package's desired state and status, such as `ii`, `rc` and `hi`.
- `dpkg -L <package>` lists a package's files, and `dpkg -S <path>` finds the package that owns a file, by its recorded path.
- `dpkg-query -W -f` prints exactly the fields you ask for, which is what scripts should use.
- `apt-cache policy` compares the installed version with the candidate and shows where each version comes from.
- `apt-mark` marks packages manual or auto, which decides what `autoremove` may remove, and holds packages at their current version.
