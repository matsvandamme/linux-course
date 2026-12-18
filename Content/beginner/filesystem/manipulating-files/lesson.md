# Creating, copying, moving and deleting

Most day-to-day work on a Linux system comes down to five verbs: create, copy, move, rename and delete. The commands are short, and they do exactly what you ask, with no recycle bin and usually no "are you sure?". This lesson shows you how to use them, how to aim them at many files at once with **globs**, and the habits that keep you from deleting the wrong thing.

The examples start with `cd "$(mktemp -d)"`, which moves you into a fresh, empty scratch directory under `/tmp`, so you can try them as often as you like.

## Creating files and folders

You met both commands in Shell basics: `touch` creates empty files, and `mkdir -p` creates a folder together with any missing parents. Both accept several names at once. `tree` draws the result:

```console verify=output
$ cd "$(mktemp -d)"
$ mkdir -p project/src project/docs
$ touch project/README.md project/src/main.c
$ tree project
project
├── README.md
├── docs
└── src
    └── main.c

3 directories, 2 files
```

## Globs: naming many files at once

A **glob** is a pattern with wildcards. Before running a command, the shell replaces each glob with the sorted list of names that match it. The command never sees the pattern, only the names.

| Pattern | Matches |
|---|---|
| `*` | Any run of characters, including none |
| `?` | Exactly one character |
| `[abc]` | One character from the list; `[0-9]` is any digit |
| `[!abc]` | One character *not* in the list |

`echo` is the perfect way to preview a glob, because it just prints the words it receives:

```console verify=output
$ cd "$(mktemp -d)"
$ touch report1.txt report2.txt report10.txt notes.md .secret.txt
$ echo *.txt
report1.txt report10.txt report2.txt
$ echo report?.txt
report1.txt report2.txt
$ echo report[!1].txt
report2.txt
$ echo *
notes.md report1.txt report10.txt report2.txt
$ echo .*
.secret.txt
```

Three rules explain everything above:

- **Hidden files are left out.** `*` doesn't match a leading dot, so `.secret.txt` only appears when the pattern itself starts with `.`.
- **Globs are case-sensitive.** `*.txt` doesn't match `REPORT.TXT`.
- **The names are sorted**, character by character, which is why `report10.txt` comes before `report2.txt`.

If nothing matches, bash passes the pattern on unchanged, and the command complains about a file literally called `*.pdf`:

```console verify=output exit=2
$ cd "$(mktemp -d)"
$ ls *.pdf
ls: cannot access '*.pdf': No such file or directory
```

> [!TIP]
> Before you run a command with a glob, especially `rm`, run it with `echo` or `ls` first. You'll see exactly which names the shell will hand over.

## Copying: cp

`cp source destination` copies a file. If the destination is an existing directory, the copy goes inside it with the same name, and you can then name several sources at once:

```bash
cp notes.txt notes-backup.txt
cp report1.txt report2.txt archive/
```

`cp` refuses to copy a directory unless you ask for a recursive copy with `-r`; without it, you get `cp: -r not specified; omitting directory`. Watch out for one detail: if the destination directory *already exists*, `cp -r src dest` puts the copy *inside* it, as `dest/src`.

### -r or -a?

`-r` copies the contents, but each copy is a new file: it gets the current time as its modification time, and it belongs to whoever ran `cp`. `-a` (*archive*) copies recursively and preserves as much as it can: timestamps, permissions, ownership (when allowed), and symbolic links as links. Use it for backups.

```console verify=output
$ cd "$(mktemp -d)"
$ mkdir src
$ echo "keep me" > src/a.txt
$ touch -d '2020-05-05' src/a.txt
$ cp -a src copy-a
$ stat -c '%y %n' src/a.txt copy-a/a.txt
2020-05-05 00:00:00.000000000 +0000 src/a.txt
2020-05-05 00:00:00.000000000 +0000 copy-a/a.txt
```

Try `cp -r src copy-r` and `stat -c '%y %n' copy-r/a.txt` yourself: that copy is dated today.

::exercise[faithful-copy]

## Moving and renaming: mv

`mv` does both jobs, because a rename *is* a move: `mv old new` gives a file a new name, and `mv file folder/` moves it into a folder. It works on directories without any extra option.

```console verify=output
$ cd "$(mktemp -d)"
$ touch draft.txt
$ mkdir archive
$ mv draft.txt final.txt
$ mv final.txt archive/
$ tree
.
└── archive
    └── final.txt

2 directories, 1 file
```

Within one filesystem, `mv` only rewrites directory entries, so even a huge file moves instantly. Across filesystems it has to copy the data and then delete the original.

> [!WARNING]
> `mv` and `cp` silently **overwrite** an existing destination file. Add `-i` (*interactive*) to be asked first, or `-n` (*no-clobber*) to never overwrite. A second trap: `mv *.jpg photos` when `photos` doesn't exist fails if several files match, but with exactly one match it renames that file to `photos`. Create the folder first.

::exercise[sort-the-inbox]

## Deleting: rm and rmdir

`rm` removes files. There's no recycle bin: once a name is gone, it's gone.

- `rmdir folder` removes a directory, but only if it's **empty**. That makes it the safe choice: it can't take anything else with it.
- `rm -r folder` removes a directory and everything inside it, however deep.
- `rm -i` asks before each removal, and `rm -I` asks once before removing more than three files or recursing, a good compromise for big jobs.
- `rm -f` (*force*) never asks and ignores missing files. Combined with `-r` it's powerful and unforgiving, so think twice when you type `rm -rf`.

```console verify=output exit=1
$ cd "$(mktemp -d)"
$ mkdir -p box
$ touch box/thing
$ rmdir box
rmdir: failed to remove 'box': Directory not empty
```

An interactive removal looks like this; answer `y` to delete or `n` to keep each file:

```bash
rm -i *.txt
```

### Habits that save you

- **Check where you are** with `pwd` before a relative `rm -r`.
- **Preview globs** with `ls` or `echo`, then press the Up arrow and change only the command name to `rm`.
- **Mind the spaces.** `rm -r ~/old stuff` removes two things, `~/old` and `stuff`. Quote names that contain spaces.
- **`/` is protected.** GNU `rm` refuses `rm -r /` unless you add `--no-preserve-root`, but nothing protects your home directory or anything else from a mistyped path.

::exercise[clean-the-build]

## What you learned

- `mkdir -p` and `touch` create, `cp` copies, `mv` moves and renames, `rm` and `rmdir` delete.
- The shell expands globs (`*`, `?`, `[...]`) into sorted, matching names before the command runs; they skip hidden files and are case-sensitive.
- `cp -r` copies directories; `cp -a` also keeps timestamps, permissions and links, which is what a backup needs.
- `mv` and `cp` overwrite silently unless you add `-i` or `-n`.
- `rmdir` only removes empty directories; `rm -r` removes everything below, so preview first and consider `-i` or `-I`.
