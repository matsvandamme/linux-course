# Comparing and patching files

"What changed?" is one of the most useful questions in system administration. A service stopped working after someone edited its config; a colleague sends you their fix; two downloads should be identical but you're not sure. This lesson shows how to compare text files with `diff`, compare any files byte by byte with `cmp`, and record and replay changes with `patch`.

Your lesson folder, `~/lessons/comparing-files`, holds two versions of an app config, two small binary files, a message of the day, two firmware images and a small website project with a colleague's patch.

## diff: what changed between two text files

`diff` compares two files line by line and lists the differences. Give it the **old** file first and the **new** file second:

```console verify=output exit=1
$ cd ~/lessons/comparing-files
$ diff app.conf.orig app.conf
3,4c3,4
< port = 8080
< workers = 2
---
> port = 8443
> workers = 4
6c6,7
< cache = off
---
> cache = on
> timeout = 30
```

This is diff's *normal* format. Each change starts with a line such as `3,4c3,4`: lines 3 to 4 of the first file were **c**hanged into lines 3 to 4 of the second. The other letters are `a` for lines **a**dded and `d` for lines **d**eleted. Lines from the first file are marked `<`, lines from the second `>`, and `---` separates the two sides.

`diff` also reports through its exit status. Like `grep`'s, it's **0** when the files are identical (and nothing is printed), **1** when they differ, and **2** for trouble, such as a missing file.

## diff -u: the unified format

The normal format is hard to read for anything bigger. `diff -u` produces the **unified** format, which shows each change in its context. It's what you'll see in code reviews, mailing lists and `git`:

```console verify=output exit=1
$ cd ~/lessons/comparing-files
$ diff -u app.conf.orig app.conf
--- app.conf.orig	2026-06-01 10:00:00.000000000 +0000
+++ app.conf	2026-06-01 11:30:00.000000000 +0000
@@ -1,6 +1,7 @@
 # App settings
 name = shop
-port = 8080
-workers = 2
+port = 8443
+workers = 4
 log_level = info
-cache = off
+cache = on
+timeout = 30
```

Read it line by line:

| Line | Meaning |
|---|---|
| `--- app.conf.orig …` | The old file, with its modification time |
| `+++ app.conf …` | The new file, with its modification time |
| `@@ -1,6 +1,7 @@` | A **hunk** header: this piece covers 6 lines of the old file starting at line 1, and 7 lines of the new file starting at line 1 |
| a line starting with a space | **Context**: the same in both files |
| a line starting with `-` | Only in the old file: removed |
| a line starting with `+` | Only in the new file: added |

A changed line appears as a `-` line followed by a `+` line. By default, `diff -u` shows three lines of context around each change; when changes are close together, as here, their hunks merge into one. A long file with changes far apart gets several hunks, each with its own `@@` header.

To compare whole folders, add `-r` (`--recursive`): `diff -ru old-folder new-folder` compares every file inside them, pairing files by name.

## cmp: byte by byte, for any file

`diff` is made for text. For binary files, such as images, archives and programs, it can only say that they differ:

```console verify=output exit=1
$ cd ~/lessons/comparing-files
$ diff logo-v1.bin logo-v2.bin
Binary files logo-v1.bin and logo-v2.bin differ
```

`cmp` compares any two files byte by byte and tells you **where** the first difference is:

```console verify=output exit=1
$ cd ~/lessons/comparing-files
$ cmp logo-v1.bin logo-v2.bin
logo-v1.bin logo-v2.bin differ: byte 29, line 2
```

Bytes are counted from 1, and the line number counts newline bytes, which means little in a binary file. `cmp` stops at the first difference and prints nothing at all if the files are identical. Two options are worth knowing:

- `cmp -l` lists **every** differing byte: its position, then the two byte values in octal.
- `cmp -s` prints nothing and only sets the exit status, 0 for identical and 1 for different, which is perfect for scripts.

::exercise[first-different-byte]

## Making a patch

The output of `diff -u` is called a **patch** (or *diff*). It records exactly how to turn the old file into the new one, and it's much smaller than the file itself, so people mail and publish patches instead of whole files. To save it, redirect diff's output into a file with `>`:

```bash
diff -u app.conf.orig app.conf > app.patch
```

> [!WARNING]
> The order matters: **old first, new second**. Swap them and your patch undoes the change instead of making it.

::exercise[make-a-patch]

## Applying a patch

`patch` reads a patch and makes the changes it describes. It reads the patch from its *standard input*, so you feed it the file with `<`, the opposite of `>`; `patch -i app.patch` does the same. Your lesson folder already holds `app.patch`, made with exactly the `diff -u` command above. Here's the round trip on a copy of the old config:

```console verify=output
$ cd ~/lessons/comparing-files
$ cp app.conf.orig /tmp/test.conf
$ patch /tmp/test.conf < app.patch
patching file /tmp/test.conf
$ cmp /tmp/test.conf app.conf
```

`cmp` printed nothing: the patched copy is now identical to `app.conf`. Naming the file to patch, as here, is the simplest way to apply a patch to a single file.

A few options you'll use often:

| Option | Effect |
|---|---|
| `--dry-run` | Show what would happen without changing any file |
| `-R` | Reverse: apply the patch backwards, undoing it |
| `-pN` | Strip N leading folders from the file names in the patch |
| `-d DIR` | Change to folder DIR first |

When you don't name the file to patch, `patch` takes the names from the `---` and `+++` header lines.

### Patches with folders: -p0 and -p1

A patch for a whole project names every file with a path. Patches made with `git`, and many others, put an imaginary `a/` folder in front of the old names and `b/` in front of the new ones:

```text
--- a/config/settings.ini	2026-06-02 09:00:00.000000000 +0000
+++ b/config/settings.ini	2026-06-02 09:15:00.000000000 +0000
```

Your files aren't in a folder called `a`, of course: in your project, the file is just `config/settings.ini`. That's what `-p` is for. It strips leading path components, counting slashes:

| Option | `a/config/settings.ini` becomes |
|---|---|
| `-p0` | `a/config/settings.ini` (unchanged) |
| `-p1` | `config/settings.ini` |
| `-p2` | `settings.ini` |

So you change into the top folder of the project and apply the patch with `-p1`. Use `--dry-run` first to check that every file is found:

```console verify=output
$ cd ~/lessons/comparing-files/shop
$ patch -p1 --dry-run < ../colleague.patch
checking file config/settings.ini
checking file templates/footer.html
```

With the wrong `-p`, or from the wrong folder, `patch` can't find the files and **asks you** which file to patch:

```text
can't find file to patch at input line 4
Perhaps you used the wrong -p or --strip option?
The text leading up to this was:
--------------------------
|diff -ru a/config/settings.ini b/config/settings.ini
|--- a/config/settings.ini	2026-06-02 09:00:00.000000000 +0000
|+++ b/config/settings.ini	2026-06-02 09:15:00.000000000 +0000
--------------------------
File to patch:
```

Don't type a guess: press Return, answer `y` to *Skip this patch?*, and run the command again with the right `-p` from the right folder.

Two more messages you'll meet:

- `Reversed (or previously applied) patch detected!  Assume -R? [n]` means the change seems to be in the file already, usually because you've applied the patch before. Press Return twice to answer no and skip it.
- When part of a patch doesn't fit, `patch` saves the rejected piece in a file ending in `.rej`, next to the file it couldn't change, and exits with status 1. Read the `.rej` file and make that change by hand.

::exercise[apply-a-patch]

## What you learned

- `diff old new` lists changed lines; `diff -u` adds context and is the standard patch format. Exit status 0 means identical, 1 different.
- In unified format, `---`/`+++` name the old and new file, `@@ -start,count +start,count @@` heads each hunk, and lines start with a space, `-` or `+`.
- `cmp` compares any files byte by byte and reports the first difference; `-l` lists them all and `-s` is silent.
- `diff -u old new > fix.patch` makes a patch, `patch < fix.patch` applies it, `-R` undoes it, and `-p1` strips the `a/` and `b/` folders.
