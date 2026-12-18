# Software outside apt

Not everything you need is in Ubuntu's repositories. A vendor may hand you a `.deb` file, you may want to package your own scripts, or a tool may only exist as source code. In this lesson you'll look inside a `.deb`, build and install one yourself, and then compile a program from a source tarball and install it where the package manager won't trip over it.

## What's inside a .deb

A `.deb` file is an `ar` archive, an old and simple archive format, with exactly three members:

```console verify=output
$ ar t /var/cache/apt/archives/cowsay_*.deb
debian-binary
control.tar.xz
data.tar.xz
```

- `debian-binary` holds the format version, `2.0`.
- `control.tar` holds the **control** information: the `control` file with the package's name, version and dependencies, plus optional install scripts and the list of conffiles.
- `data.tar` holds the files themselves, laid out as they'll appear below `/`.

The two tar archives may be compressed with xz, zstd or gzip, which is what their extension tells you. You don't need `ar` to look inside: `dpkg-deb` reads a package file without installing it. `--info` shows the control information, `--contents` lists the files, and `--field` picks single fields:

```console verify=output
$ dpkg-deb --field /var/cache/apt/archives/cowsay_*.deb Package Architecture Depends
Package: cowsay
Architecture: all
Depends: libtext-charwidth-perl, perl:any
```

`Architecture: all` means the package contains no compiled code, so the same file works on every processor. A package with programs in machine code has an architecture such as `amd64` or `arm64` instead.

## Building your own package

`dpkg-deb --build` turns a directory into a `.deb`. The directory contains the files at the paths where they should be installed, plus a `DEBIAN` directory with the `control` file:

```text
pm-greet/
├── DEBIAN/
│   └── control
└── usr/
    └── bin/
        └── pm-greet
```

A binary package's `control` file must have five fields. The `Description` starts with a one-line summary; further lines are a longer description and must start with a space:

```text
Package: pm-greet
Version: 1.0
Architecture: all
Maintainer: Your Name <you@example.com>
Description: greets the user
 A tiny example package built with dpkg-deb.
```

Package names may only contain lowercase letters, digits and the characters `+`, `-` and `.`. Then build it, from the directory that contains `pm-greet`:

```bash
dpkg-deb --root-owner-group --build pm-greet
```

That writes `pm-greet.deb` next to the directory. `--root-owner-group` records every file as owned by `root`. Without it, the files keep your own user and group IDs, and after installing, a program in `/usr/bin` would belong to you rather than to root.

> [!NOTE]
> Real Debian and Ubuntu packages are built from source packages with tools such as `dpkg-buildpackage` and `debhelper`, which also add checksums, documentation and dependency information automatically. `dpkg-deb` is the bottom layer those tools use, and it's enough for small in-house packages.

## Installing a local .deb

To install a `.deb` file, give `apt` its **path**:

```bash
sudo apt install ./pm-greet.deb
```

The `./` matters: without a slash, `apt` looks for a package *named* `pm-greet.deb` in the repositories. With a path, it installs the file and fetches any dependencies it declares from your repositories, just as for a normal package.

The low-level way is `sudo dpkg -i pm-greet.deb`. `dpkg` installs the file but doesn't fetch dependencies: if any are missing, the package is left unpacked but not configured, and `dpkg -l` shows `iU`. `sudo apt --fix-broken install` then downloads what's missing and finishes the job. Either way, the package is now in the `dpkg` database, so `dpkg -L` lists its files and `apt remove` removes it cleanly. If you rebuild a package without changing its version, `apt install` answers that it's `already the newest version`; add `--reinstall` to install the new file anyway.

::exercise[build-a-deb]

## Building from source

Some software is only published as source code, usually as a **tarball**: a `.tar.gz` or `.tar.xz` archive named after the program and its version. The classic routine is:

1. **Unpack** it with `tar -xf name-1.0.tar.gz`, and `cd` into the directory it creates.
2. **Read** the `README` or `INSTALL` file. Projects differ, and these files say what to run.
3. **Configure**, if there's a `configure` script: `./configure` checks your system and writes a `Makefile` to match. Smaller projects ship a ready `Makefile` instead.
4. **Build** with `make`, which reads the `Makefile` and runs the compiler. This step runs as you, not as root.
5. **Install** with `sudo make install`, which copies the results into system directories.

A `Makefile` is a list of *targets*, such as `install`, each with the commands that produce it. Most `Makefile`s use a variable called `PREFIX` for the base directory of the installation, and on the command line you can override any variable: `make install PREFIX=/opt/rot13` would install into `/opt/rot13/bin`. Projects that use `configure` take it as `./configure --prefix=…` instead.

## Why /usr/local?

The default prefix of almost every source package is `/usr/local`, and for good reason:

- `/usr` belongs to the package manager. Debian's policy forbids packages to put any files in `/usr/local`: it's reserved for the local administrator. Software you install by hand there can't overwrite a packaged file, and a package upgrade can't overwrite yours.
- `/usr/local` mirrors the layout of `/usr`: `bin`, `lib`, `share/man` and so on. Your `PATH` lists `/usr/local/bin` before `/usr/bin`, so a program you built yourself wins over a packaged one with the same name:

```console verify=output
$ ls /usr/local
bin
etc
games
include
lib
man
sbin
share
src
$ echo $PATH
/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
```

The price is that no package manager tracks these files: `dpkg -S` doesn't know them, `apt upgrade` never updates them, and there's no `apt remove`. Keep the unpacked source directory, because its `make uninstall`, if the project provides one, is your only clean way back.

> [!TIP]
> To install without `sudo`, use a prefix in your home directory: `make install PREFIX=~/.local` puts programs in `~/.local/bin`, which Ubuntu's `~/.profile` adds to your `PATH` at login when it exists.

::exercise[make-install]

## What you learned

- A `.deb` is an `ar` archive with `debian-binary`, `control.tar` and `data.tar`; `dpkg-deb` inspects and builds them.
- A package needs `DEBIAN/control` with `Package`, `Version`, `Architecture`, `Maintainer` and `Description`, and `--root-owner-group` gives its files to root.
- `sudo apt install ./file.deb` installs a local package and resolves its dependencies; `dpkg -i` doesn't.
- Source tarballs are built with `make` and installed with `sudo make install`, normally into `/usr/local`, where no package manager tracks or overwrites them.
