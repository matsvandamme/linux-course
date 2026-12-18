# Repositories and sources

Every package `apt` installs comes from a **repository**: a web server or directory with package files, an index of them and a signature that proves who published it. In this lesson you'll read the file that tells Ubuntu which repositories to use, learn what its suites and components mean, see how signatures protect you, and add a repository of your own. At the end, you'll see how other distributions do the same jobs.

## Where apt looks: sources files

`apt` reads its list of repositories from the files in `/etc/apt/sources.list.d/`. Since Ubuntu 24.04, Ubuntu's own repositories are in `ubuntu.sources`, and the classic `/etc/apt/sources.list` only points there:

```console verify=output
$ cat /etc/apt/sources.list
# Ubuntu sources have moved to the /etc/apt/sources.list.d/ubuntu.sources
# file, which uses the deb822 format. Use deb822-formatted .sources files
# to manage package sources in the /etc/apt/sources.list.d/ directory.
# See the sources.list(5) manual page for details.
```

The **deb822** format is a list of `Field: value` lines, the same style as a package's control file. A blank line separates one source, a *stanza*, from the next. Here are the fields of `ubuntu.sources` without its long comments:

```console verify=output
$ grep -E '^(Types|Suites|Components|Signed-By):' /etc/apt/sources.list.d/ubuntu.sources
Types: deb
Suites: noble noble-updates noble-backports
Components: main universe restricted multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
Types: deb
Suites: noble-security
Components: main universe restricted multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
```

| Field | Meaning |
|---|---|
| `Types` | `deb` for binary packages, `deb-src` for source code, or both. |
| `URIs` | The base address of the archive. |
| `Suites` | Which parts of the archive, by release name: `noble` and its pockets, explained below. |
| `Components` | Which sections of each suite. |
| `Signed-By` | The keyring whose keys must have signed this repository's index. |
| `Enabled` | Optional. `Enabled: no` switches a stanza off without deleting it. |

`apt` combines every suite with every component of its stanza, so the first stanza alone stands for twelve indexes. The `URIs` line is left out above because it depends on your processor: Intel and AMD machines use `http://archive.ubuntu.com/ubuntu/` and `http://security.ubuntu.com/ubuntu/`, while ARM machines like this one use `http://ports.ubuntu.com/ubuntu-ports/`.

```bash
grep URIs /etc/apt/sources.list.d/ubuntu.sources
```

You'll still meet the older **one-line format** in `.list` files and in instructions on the web. This line means the same as one suite of the first stanza:

```text
deb [signed-by=/usr/share/keyrings/ubuntu-archive-keyring.gpg] http://archive.ubuntu.com/ubuntu/ noble main universe restricted multiverse
```

## Suites and pockets

An Ubuntu release, such as 24.04 *Noble Numbat*, isn't one fixed set of packages. Its archive is split into **pockets**, and each pocket is a suite you can enable:

| Suite | Contains |
|---|---|
| `noble` | The packages exactly as 24.04 was released. This never changes. |
| `noble-security` | Security fixes for those packages. |
| `noble-updates` | Other bug fixes for those packages. |
| `noble-backports` | Newer software that 24.04 wasn't released with, with less testing and no review by the security team. |
| `noble-proposed` | Updates being tested before they move to `-updates`. Not enabled by default. |

`apt` treats the enabled suites as one big pool and normally picks the newest version it finds, so with `noble` and `noble-updates` enabled, you get the fixed version. Backports are the exception: their index is marked *NotAutomatic*, which gives it priority 100 instead of 500, so `apt` only installs a package from there when you ask for it explicitly, as in `sudo apt install <package>/noble-backports`, and then keeps it updated. Security fixes have their own stanza so that you can change the others without losing them; never disable it.

To change your sources, edit the file as root, for example with `sudo nano /etc/apt/sources.list.d/ubuntu.sources`, and then run `sudo apt update`, which downloads the indexes of the new set of suites and deletes the ones you dropped. `apt-cache policy` without arguments lists every index `apt` knows, with its priority, so you can check the result.

::exercise[drop-backports]

## Components

Each suite is divided into four **components**:

| Component | Contents | Maintained by |
|---|---|---|
| `main` | Free, open-source software | Canonical |
| `restricted` | Closed-source software, mostly hardware drivers | Canonical |
| `universe` | Free, open-source software | The Ubuntu community |
| `multiverse` | Software that doesn't meet all open-source requirements | The Ubuntu community |

Packages in `universe` and `multiverse` get security updates from volunteers, or from Canonical through an Ubuntu Pro subscription. A package's `Section` field shows where it lives: in `main` it's a plain section, and in the other components the component is in front:

```console verify=output
$ apt-cache show --no-all-versions bash | grep ^Section
Section: shells
$ apt-cache show cowsay | grep ^Section
Section: universe/games
```

## Signatures: Signed-By and keyrings

Anyone could run a server that pretends to be Ubuntu's archive. This is how `apt` notices:

1. Each suite publishes a `Release` file listing the checksum of every index file. The signed version, `InRelease`, wraps that list in a digital signature.
2. `apt update` downloads `InRelease` and checks the signature with the keys from the stanza's `Signed-By` keyring. A missing or wrong signature stops the update for that repository with an error.
3. Each index lists the checksum of every `.deb` file, so a tampered package fails the check when it's downloaded.

You can see both ends of that chain. The copies `apt` downloaded are in `/var/lib/apt/lists/`:

```console verify=output
$ head -1 /var/lib/apt/lists/*_dists_noble-security_InRelease
-----BEGIN PGP SIGNED MESSAGE-----
$ grep -E '^(Origin|Suite|Components):' /var/lib/apt/lists/*_dists_noble-security_InRelease
Origin: Ubuntu
Suite: noble-security
Components: main restricted universe multiverse
$ gpg --show-keys /usr/share/keyrings/ubuntu-archive-keyring.gpg 2>/dev/null | grep uid
uid                      Ubuntu Archive Automatic Signing Key (2012) <ftpmaster@ubuntu.com>
uid                      Ubuntu CD Image Automatic Signing Key (2012) <cdimage@ubuntu.com>
uid                      Ubuntu Archive Automatic Signing Key (2018) <ftpmaster@ubuntu.com>
```

### Adding a third-party repository

Software vendors often publish their own repository. The safe pattern has two steps:

1. Save the vendor's public key in `/etc/apt/keyrings/`, a directory for keys that belong to one repository each.
2. Create a `.sources` file in `/etc/apt/sources.list.d/` whose `Signed-By` names that key file.

Because the key is named in only one stanza, it can only vouch for that one repository. Old instructions use `apt-key add` or put keys in `/etc/apt/trusted.gpg.d/`, which makes `apt` trust the key for *every* repository; avoid that. Also avoid `Trusted: yes`, which tells `apt` to skip the signature check altogether.

> [!NOTE]
> A **PPA** (Personal Package Archive) is a repository hosted on Launchpad. On desktop and cloud images, `sudo add-apt-repository ppa:<owner>/<name>` writes the source file and installs the key in one go.

### A repository on disk

A repository doesn't need a web server: `URIs: file:/some/directory` works too. A small repository can also be **flat**: all files in one directory, without suites and components. Then `Suites` is a path ending in `/` (usually `./`) and there's no `Components` line.

This lesson's setup built a flat, signed repository in `/srv/pm-repo`:

```console verify=output
$ ls /srv/pm-repo
InRelease
Packages
Packages.gz
Release
pm-archive-keyring.gpg
pm-motd_1.0_all.deb
```

> [!TIP]
> `sudo apt update` refreshes every source. When you've only changed one, you can refresh just that one: `sudo apt update -o Dir::Etc::SourceList=sources.list.d/pm-repo.sources -o Dir::Etc::SourceParts=- -o APT::Get::List-Cleanup=0`. The last option stops `apt` from deleting the indexes of all the other sources.

::exercise[local-repo]

## Other distributions

Every major distribution family has the same two layers: a low-level tool that installs one package file, and a high-level tool that resolves dependencies from repositories. Only the names change:

| Task | Debian, Ubuntu | Fedora, RHEL | openSUSE | Arch Linux |
|---|---|---|---|---|
| Package file | `.deb` | `.rpm` | `.rpm` | `.pkg.tar.zst` |
| Low-level tool | `dpkg` | `rpm` | `rpm` | `pacman` |
| Refresh the index | `apt update` | `dnf makecache` | `zypper refresh` | `pacman -Sy` |
| Upgrade everything | `apt upgrade` | `dnf upgrade` | `zypper update` | `pacman -Syu` |
| Search | `apt search` | `dnf search` | `zypper search` | `pacman -Ss` |
| Show details | `apt show` | `dnf info` | `zypper info` | `pacman -Si` |
| Install | `apt install` | `dnf install` | `zypper install` | `pacman -S` |
| Remove | `apt remove` | `dnf remove` | `zypper remove` | `pacman -R` |
| Remove unneeded dependencies | `apt autoremove` | `dnf autoremove` | `zypper remove --clean-deps` | `pacman -Rs` |
| Files in a package | `dpkg -L` | `rpm -ql` | `rpm -ql` | `pacman -Ql` |
| Package owning a file | `dpkg -S` | `rpm -qf` | `rpm -qf` | `pacman -Qo` |
| Install a local file | `apt install ./x.deb` | `dnf install ./x.rpm` | `zypper install ./x.rpm` | `pacman -U x.pkg.tar.zst` |
| Hold a package | `apt-mark hold` | `dnf versionlock` (plugin) | `zypper addlock` | `IgnorePkg` in `/etc/pacman.conf` |

Two details differ in practice. `dnf` refreshes its metadata automatically when it's older than a set age, so you rarely run `makecache` yourself. And on Arch, never run `pacman -Sy` alone: refreshing the index without upgrading leaves a half-updated system, so always use `-Syu`.

### Snap and Flatpak

**Snap** (from Canonical, used by Ubuntu) and **Flatpak** (common for desktop applications on many distributions) work across distributions. A snap or flatpak bundles most of its dependencies, runs in a sandbox, and installs from its own store rather than the distribution's repositories: the Snap Store for snaps, and usually Flathub for flatpaks. The trade-off is size and isolation: each application carries its own libraries instead of sharing the system's.

```bash
snap find hello
sudo snap install hello
flatpak install flathub org.gnome.Calculator
```

> [!LIMITATION]
> Neither tool is installed in this course computer: `snapd` needs systemd and a real system, which a container doesn't provide. On a normal Ubuntu machine, `snap list` shows the snaps you have, and `snapd` updates them automatically several times a day.

## What you learned

- `apt` reads its repositories from deb822 `.sources` files in `/etc/apt/sources.list.d/`; Ubuntu's are in `ubuntu.sources`.
- A stanza combines `Types`, `URIs`, `Suites` (the release and its `-security`, `-updates` and `-backports` pockets), `Components` (`main`, `restricted`, `universe`, `multiverse`) and `Signed-By`.
- `apt` checks each repository's signed `InRelease` against the keyring named in `Signed-By`; third-party keys belong in `/etc/apt/keyrings/`, one per repository.
- `dnf` and `rpm`, `zypper` and `rpm`, and `pacman` do the same jobs as `apt` and `dpkg`, while Snap and Flatpak install sandboxed applications from their own stores.
