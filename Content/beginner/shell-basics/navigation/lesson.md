# Finding your way around

Linux keeps every file in one big tree of directories. (*Directory* and *folder* mean the same thing.) The shell always has a **current directory**, the place where you are, and most commands work there unless you say otherwise.

## One tree, starting at /

The tree starts at the **root directory**, written as a single slash: `/`. Everything hangs below it: system settings in `/etc`, programs in `/usr/bin`, and home directories in `/home`. Your home directory is `/home/learner`, and the shell abbreviates it to `~`.

## Where am I? pwd

`pwd` (*print working directory*) shows where you are:

```console verify=output
$ pwd
/home/learner
```

## What's here? ls

`ls` lists the current directory, and `ls path` lists another one without moving:

```bash
ls
ls /etc
```

## Moving: cd

`cd` (*change directory*) moves you. Watch how `pwd` changes:

```console verify=output
$ cd /usr/share
$ pwd
/usr/share
$ cd ..
$ pwd
/usr
$ cd
$ pwd
/home/learner
$ cd -
/usr
```

Here's what each move did:

- `cd /usr/share` moved to an exact place.
- `cd ..` went **up** one level. `..` always means "the parent of where I am".
- `cd` on its own went home. So does `cd ~`.
- `cd -` jumped back to the previous directory and printed its name.

## Absolute and relative paths

A path can be written in two ways:

- An **absolute path** starts with `/` and describes the full route from the root: `/usr/share/doc`. It works no matter where you are.
- A **relative path** doesn't start with `/`. It starts from the current directory: from `/usr`, the path `share/doc` reaches the same place.

Two special names help with relative paths: `.` means "here" and `..` means "one level up". So from `/usr/share`, the path `../bin` is `/usr/bin`.

`~` works inside paths too: `~/lessons` is `/home/learner/lessons` from anywhere.

```console verify=output
$ echo ~
/home/learner
```

> [!TIP]
> The prompt shows where you are: `learner@linuxcourse:/etc$` means you're in `/etc`. When you're lost, `pwd` tells you exactly, and `cd` takes you home.

::exercise[go-to-etc]

## Exploring

Finding your way is mostly a loop: `ls` to look around, `cd` to step in, and `cd ..` to back out. Try it on the maze in your lesson folder. Each time you run setup it's built differently, so there's no shortcut.

::exercise[find-the-treasure]

## What you learned

- `pwd` shows where you are, `ls` shows what's there, and `cd` moves.
- Absolute paths start at `/`. Relative paths start from the current directory, using `.` and `..`.
- `~` is your home directory, bare `cd` goes there, and `cd -` goes back.
