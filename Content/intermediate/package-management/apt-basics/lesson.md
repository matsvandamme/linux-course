# apt basics

On Ubuntu you rarely download programs from websites. You ask the **package manager** for them by name, and it fetches them from Ubuntu's archive, checks their signatures, installs everything they depend on, and remembers every file it put on disk so it can remove them again cleanly. In this lesson you'll learn the everyday `apt` commands, and what each one actually changes on your system.

## Packages, dpkg and apt

A **package** is a `.deb` file: an archive of the files a program needs, plus **metadata** such as its name, version, a description and the other packages it **depends** on.

Two layers of tools work with packages:

| Layer | Tool | What it does |
|---|---|---|
| Low level | `dpkg` | Unpacks a `.deb` file it's given, runs its install scripts, and records every installed file in its database, `/var/lib/dpkg/status`. It never downloads anything and doesn't fetch missing dependencies. |
| High level | `apt` | Knows which **repositories** (package archives) you use, works out the dependencies, downloads the `.deb` files and then hands them to `dpkg`. |

In practice you use `apt` and let it drive `dpkg`. The next lesson shows how to query `dpkg`'s database directly.

> [!NOTE]
> `apt` is designed for people at a terminal, and its output may change between versions. When it notices that its output isn't going to a terminal, it prints `WARNING: apt does not have a stable CLI interface`. Scripts should use the older `apt-get` and `apt-cache`, which accept the same everyday commands and keep a stable interface. You'll see both in this module.

## The package index: apt update

`apt` doesn't ask the internet what exists each time you search. It keeps a local copy of each repository's **package index**, the list of every available package and version, in `/var/lib/apt/lists/`. Refreshing that copy is a separate step:

```bash
sudo apt update
```

`apt update` downloads the latest indexes and then tells you how many installed packages could be upgraded. It doesn't install or upgrade anything itself. Upgrading is a different command:

| Command | What it changes |
|---|---|
| `sudo apt update` | Only the package index in `/var/lib/apt/lists/`. No software changes. |
| `sudo apt upgrade` | Installs newer versions of installed packages. It may install new packages to satisfy dependencies, but never removes any; an upgrade that would need a removal is held back. |
| `sudo apt full-upgrade` | Like `upgrade`, but also removes packages when that's needed to upgrade the system as a whole. |

The usual routine is `sudo apt update` followed by `sudo apt upgrade`. Running `upgrade` on a stale index installs nothing new, because `apt` only knows about the versions in its last index.

> [!LIMITATION]
> Your course computer may not have internet access, so `apt update` may print `Failed to fetch` warnings and keep the old indexes. That's fine: the image ships with an index, and with the downloaded files for `cowsay`, `sl`, `figlet` and `fortune-mod` in `/var/cache/apt/archives/`, so those four packages install without a network. Don't run `sudo apt clean`: it empties that cache.

## Finding packages: search and show

`apt search` looks for a pattern in the package names and descriptions of the index, and `apt show` prints one package's details:

```bash
apt search cowsay
apt show cowsay
```

Neither needs `sudo`, because they only read the index. Their script-friendly equivalents are `apt-cache search` and `apt-cache show`. With `--names-only`, the search ignores the descriptions; the `^` makes the pattern match only at the start of a name:

```console verify=output
$ apt-cache search --names-only '^cowsay'
cowsay - configurable talking cow
cowsay-off - configurable talking cow (offensive cows)
```

`show` prints a lot of fields, so pick out the interesting ones with `grep`:

```console verify=output
$ apt-cache show cowsay | grep -E '^(Package|Section|Depends|Suggests):'
Package: cowsay
Section: universe/games
Depends: libtext-charwidth-perl, perl:any
Suggests: filters, cowsay-off
```

The relationship fields tell `apt` what else to install:

- **Depends**: required. `apt` always installs these too.
- **Recommends**: found together with the package in all but unusual setups. `apt` installs these too by default.
- **Suggests**: might be useful. `apt` only mentions them.

## Installing

Installing needs `sudo`, because it writes to system directories:

```bash
sudo apt install cowsay
```

Before changing anything, `apt` prints its plan. Depending on the plan, for example when it must download files or remove packages, it then asks `Do you want to continue? [Y/n]`, so read the plan before answering. For `cowsay` you'll see:

- `The following additional packages will be installed:` followed by `libtext-charwidth-perl`, the dependency;
- `Suggested packages:` followed by the suggestions it *won't* install;
- `Need to get 0 B/… of archives`, because the `.deb` files are already in the cache.

Then `dpkg` unpacks and sets up each package. Add `-y` to answer yes to the question automatically.

### Where did it go?

Now try running `cowsay`. bash answers `command not found`, although the installation worked. The package installed its program into `/usr/games`, and that directory isn't in your `PATH`:

```console verify=output
$ echo $PATH
/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
$ sudo apt-get install -y -qq cowsay > /dev/null 2>&1
$ ls /usr/games
cowsay
cowthink
$ /usr/games/cowsay Moo
 _____
< Moo >
 -----
        \   ^__^
         \  (oo)\_______
            (__)\       )\/\
                ||----w |
                ||     ||
```

On a normal Ubuntu login, through the console or SSH, `PAM` reads `/etc/environment`, whose `PATH` includes `/usr/games`. This course's terminal is started directly by Docker without a PAM login, so you call games by their full path. (`-qq` makes `apt-get` very quiet; in your terminal, leave it out and watch what happens.)

::exercise[first-install]

## Leaving out recommendations

Recommended packages are usually what you want, but on a small server or an offline machine you may want exactly the dependencies and nothing more. `--no-install-recommends` does that for one command:

```bash
sudo apt install --no-install-recommends fortune-mod
```

`fortune-mod` depends on `librecode0` and recommends `fortunes-min`, a collection of quotes. Both `fortune-mod` and `librecode0` are in this computer's cache, but `fortunes-min` isn't, so offline a plain `apt install fortune-mod` stops with `Unable to fetch some archives`, and installs nothing.

::exercise[no-recommends]

## Removing: remove, purge and autoremove

There are two ways to uninstall:

- `sudo apt remove figlet` deletes the package's files **except its configuration files** (`conffiles`, usually in `/etc`). If you reinstall later, your old settings are still there.
- `sudo apt purge figlet` deletes the configuration files too. It also works on a package that's already removed.

After a plain `remove`, `dpkg` still lists the package with the state **`rc`**: *r*emove was requested, and only the *c*onfig files are left. This lesson's setup removed `figlet` that way, so you can see the leftover:

```console verify=output
$ dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' figlet
rc  figlet
$ ls /etc/emacs/site-start.d/
50figlet.el
```

`50figlet.el` is the conffile `figlet` ships, and the program itself is gone. You'll meet `dpkg-query` properly in the next lesson.

> [!WARNING]
> `purge` only removes files the package itself owns. Data that a program created at run time, such as databases or files in users' home directories, usually stays behind.

::exercise[purge-figlet]

### Cleaning up dependencies

If you removed `cowsay` now, its dependency `libtext-charwidth-perl` would stay installed. `apt` remembers that it was installed **automatically**, only as a dependency, so once nothing needs it, it becomes an orphan. `autoremove` removes such orphans:

```bash
sudo apt autoremove
```

Packages you installed by name are marked **manual** and are never autoremoved. Read the list `autoremove` proposes before you confirm it: you'll learn to inspect and change these marks with `apt-mark` in the next lesson.

## What you learned

- `dpkg` installs `.deb` files and keeps the database in `/var/lib/dpkg/status`; `apt` resolves dependencies from repositories and drives `dpkg`.
- `apt update` refreshes only the package index; `apt upgrade` and `apt full-upgrade` install newer versions.
- `apt search` and `apt show` (or `apt-cache` in scripts) read the index, and `apt install` pulls in Depends and, unless told otherwise, Recommends.
- `remove` leaves conffiles behind (state `rc`), `purge` removes them too, and `autoremove` cleans up orphaned dependencies.
