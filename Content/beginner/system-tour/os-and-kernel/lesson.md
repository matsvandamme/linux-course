# Which Linux is this?

When someone says "this server runs Linux", they could mean two different things: the **kernel** called Linux, or a whole **distribution** such as Ubuntu, Debian or Fedora. Knowing which is which, and how to ask a system about both, is the first thing to check on any machine you sit down at.

## Kernel and distribution

The **kernel** is the one program that runs directly on the hardware. It starts first, stays in memory the whole time, and is in charge of the CPUs, the memory, the disks and the network. Every other program asks the kernel when it wants to read a file, use memory or talk to a device. Linux, strictly speaking, is just that kernel, started by Linus Torvalds and developed by thousands of people since.

A kernel on its own can't do much for you: there's no shell, no `ls`, no way to install software. A **distribution** (often shortened to *distro*) is a complete operating system built around the Linux kernel. Its makers pick a kernel, add thousands of programs (the shell, the GNU tools, a package manager, system services), test them together and release the result with a version number and a support schedule.

- **Ubuntu**, made by Canonical, is the distribution in this course.
- **Debian** is the distribution Ubuntu is based on.
- **Fedora**, **Arch Linux** and **openSUSE** are other popular ones.

Everything outside the kernel is called **user space**. So "Ubuntu 24.04" names a collection of user-space software plus the kernel Ubuntu builds for it, while "Linux 6.8" names only a kernel version.

## Asking the distribution: /etc/os-release

Every modern distribution describes itself in a small text file, `/etc/os-release`. Print it:

```bash
cat /etc/os-release
```

It's a list of `NAME=value` lines. The most useful ones:

| Field | Meaning | Here |
|---|---|---|
| `NAME` | The distribution's name | `Ubuntu` |
| `VERSION_ID` | The release number | `24.04` |
| `VERSION_CODENAME` | The release's code name, in lowercase | `noble` |
| `PRETTY_NAME` | A name for humans, with the point release | for example `Ubuntu 24.04.5 LTS` |
| `ID` | A short lowercase name meant for scripts | `ubuntu` |
| `ID_LIKE` | Distributions this one is derived from | `debian` |

`LTS` stands for *Long Term Support*. Ubuntu releases a new version every six months and numbers it by year and month, so 24.04 came out in April 2024. Every two years, one release is an LTS and gets five years of security updates instead of months. The `.5` in 24.04.5 is a *point release*, an updated snapshot of the same version.

To pick out single lines, use `grep`, which prints only the lines of a file that contain a piece of text. A `^` at the start of the pattern means "at the start of the line". You'll meet `grep` properly later in the course.

```console verify=output
$ grep ^ID /etc/os-release
ID=ubuntu
ID_LIKE=debian
$ grep CODENAME /etc/os-release
VERSION_CODENAME=noble
UBUNTU_CODENAME=noble
```

`/etc/os-release` is really a link to `/usr/lib/os-release`, where the distribution's packages install it. `readlink` shows where a link points:

```console verify=output
$ readlink /etc/os-release
../usr/lib/os-release
```

### lsb_release

`lsb_release` is an older command that answers the same questions, and you'll still see it in scripts and tutorials. On Ubuntu 24.04 it's a small script that reads `/etc/os-release` for you. `-a` shows everything:

```bash
lsb_release -a
```

It prints four lines: the *Distributor ID* (`Ubuntu`), a *Description* (`Ubuntu 24.04.5 LTS`), the *Release* (`24.04`) and the *Codename* (`noble`). Add `-s` (*short*) to get just the value, which is handy in scripts:

```console verify=output
$ lsb_release -is
Ubuntu
$ lsb_release -rs
24.04
$ lsb_release -cs
noble
```

Here `-i` asks for the ID, `-r` for the release and `-c` for the codename. Short options can be combined, so `-cs` is `-c -s`.

## Saving an answer to a file

In this module you'll often find a piece of information and hand it in by writing it into a file. The quickest way is `echo` plus `>`, which sends what `echo` prints into a file instead of the screen:

```bash
echo hello > ~/lessons/os-and-kernel/test.txt
cat ~/lessons/os-and-kernel/test.txt
```

`>` creates the file if it's missing and **replaces** its contents if it exists, so running the command again with a corrected answer simply overwrites the old one. You'll learn much more about `>` in the *Pipes and redirection* module.

::exercise[codename]

## Asking the kernel: uname

`uname` (*Unix name*) asks the running kernel about itself. On its own, it prints the kernel's name:

```console verify=output
$ uname
Linux
$ uname -s
Linux
$ uname -n
linuxcourse
$ uname -o
GNU/Linux
```

- `-s` is the **kernel name**: `Linux`, whichever distribution you're on. That's also what plain `uname` prints.
- `-n` is the **node name**, the machine's host name, the same as `hostname`.
- `-o` is the **operating system**. `GNU/Linux` is a reminder that a typical Linux system is the Linux kernel plus user-space tools from the GNU project, such as bash and coreutils.

The most useful option is `-r`, the **kernel release**:

```bash
uname -r
```

Here it prints a version like `7.0.14-linuxkit`. `7.0` is the kernel version, `.14` counts the bug-fix updates to it, and the part after the dash is a tag added by whoever built the kernel. Two more options:

- `-m` is the **machine hardware name**, the CPU architecture: `aarch64` on a Mac with Apple silicon, `x86_64` on an Intel Mac or a typical PC.
- `-a` prints **all** the fields on one line: kernel name, host name, release, build version and date, architecture and operating system.

```bash
uname -m
uname -a
```

The kernel also shows its version, the compiler that built it and the build date in a file:

```bash
cat /proc/version
```

You'll find out what `/proc` is in the last lesson of this module.

## Two answers that don't match

Look at your two answers side by side. `/etc/os-release` says Ubuntu 24.04, but Ubuntu 24.04 ships with Linux 6.8, and Ubuntu's kernels have releases like `6.8.0-…-generic`. Yet `uname -r` says `7.0.x-linuxkit`. Neither command is wrong.

This course runs in a **container**. A container has its own files, here Ubuntu 24.04's complete user space, but it has **no kernel of its own**. Its programs run on the kernel of the machine underneath. On a Mac, Docker Desktop starts a small Linux virtual machine, built by Docker with a kernel tagged `linuxkit`, and every container shares that one kernel.

So the two commands answer two different questions:

| Question | Ask | Answer here |
|---|---|---|
| Which distribution? | `/etc/os-release`, `lsb_release` | Ubuntu 24.04, from the container's files |
| Which kernel? | `uname -r`, `/proc/version` | Docker's `linuxkit` kernel, shared with the virtual machine |

On an ordinary Ubuntu server or laptop, both answers come from Ubuntu. Still, the lesson holds everywhere: the distribution is a set of files on disk, and the kernel is the running program those files sit on top of.

> [!WARNING]
> A common mistake is to report the kernel version when someone asks for the distribution version, or the other way round. If a support page says "requires Ubuntu 22.04 or later", check `/etc/os-release`. If it says "requires kernel 5.15 or later", check `uname -r`.

::exercise[kernel-release]

## What you learned

- The kernel is the program that runs the hardware. A distribution is a whole operating system built around it.
- `/etc/os-release` and `lsb_release` describe the distribution: name, version and codename.
- `uname` describes the running kernel: `-s` name, `-r` release, `-m` architecture and `-a` everything.
- A container brings its own distribution files but shares the host's kernel, which is why Ubuntu 24.04 here runs on a Docker `linuxkit` kernel.
- `echo text > file` saves an answer into a file, replacing what was there.
