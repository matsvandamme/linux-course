# Finding files

Sooner or later you'll ask "where did that file go?", "what's filling up this folder?" or "which program actually runs when I type this?". `find` answers the first two by walking through directory trees and testing every file it meets. For the third, `which` and `type` search the places where the shell looks for commands.

## find: the basics

A `find` command has three parts: **where** to start, **tests** that a file must pass, and **actions** to perform on the files that pass:

```bash
find ~/lessons -name '*.txt' -print
```

This starts in `~/lessons`, goes down through every subfolder, and prints each path whose name matches `*.txt`. `-print` is the default action, so you can leave it out. Without a starting point, `find` starts in the current directory, `.`.

```console verify=output
$ cd "$(mktemp -d)"
$ mkdir -p docs/old src
$ touch README.md docs/guide.md docs/old/notes.txt src/main.c src/util.c
$ find . -name '*.md' | sort
./README.md
./docs/guide.md
$ find . -type d | sort
.
./docs
./docs/old
./src
$ find . -iname 'readme*'
./README.md
```

`find` prints files in the order it meets them on disk, which isn't alphabetical, so the examples pipe the output through `sort` to keep it tidy. The tests used here:

- `-name pattern` matches the file's name (not its folder) against a glob, `*`, `?` and `[...]` as in the shell; `-iname` ignores upper and lower case.
- `-type` matches a file type: `f` for regular files, `d` for directories, `l` for symbolic links.

> [!WARNING]
> Always quote the pattern: `find . -name '*.md'`. Without quotes, the shell expands `*.md` itself *before* `find` runs, using the files in your current directory, and `find` receives the wrong pattern or an error about extra arguments.

Several tests in a row must **all** be true. Put `!` before a test to negate it, and use `-o` between two tests for "or". For example, `find . -type f ! -name '*.md'` lists every regular file that is not Markdown.

## Searching by size

`-size` compares a file's size: `+` means more than, `-` means less than, and the units are `c` (bytes), `k` (kibibytes), `M` (mebibytes) and `G` (gibibytes).

```console verify=output
$ cd "$(mktemp -d)"
$ truncate -s 2M big.iso
$ truncate -s 300K medium.jpg
$ truncate -s 100 small.txt
$ touch empty.log
$ find . -type f -size +1M
./big.iso
$ find . -type f -size -1M
./empty.log
$ find . -type f -size -1024k | sort
./empty.log
./medium.jpg
./small.txt
```

Surprised by the second result? `find` rounds every size **up** to whole units before comparing. In mebibytes, `medium.jpg` and `small.txt` both count as 1M, and "less than 1M" leaves only the empty file. Use a smaller unit, such as `-1024k`, when you mean "under a mebibyte". Searching for *big* files with `+` doesn't have this problem, which makes `find -size +100M` a classic way to discover what's eating a disk.

::exercise[the-big-one]

## Searching by age

`-mtime n` tests the modification time in days, `-mmin n` in minutes. As with sizes, `+n` means more than and `-n` less than:

```console verify=output
$ cd "$(mktemp -d)"
$ touch -d '10 days ago' old.txt
$ touch -d '2 hours ago' fresh.txt
$ find . -type f -mtime +7
./old.txt
$ find . -type f -mmin -180
./fresh.txt
```

`-mtime` counts whole 24-hour periods and ignores any fraction, so `-mtime +1` only matches files modified **at least two** days ago. `-atime` and `-ctime` work the same way for the other two timestamps, and `-newer file` matches anything modified more recently than *file*.

## Acting on what you find

Printing is only the default. Two other actions do real work:

- `-delete` removes each file that passed the tests.
- `-exec command {} \;` runs a command once per file, with `{}` replaced by the file's path. The `;` ends the command, and the backslash stops the shell from treating it as its own `;`.
- `-exec command {} +` instead collects many paths and runs the command as few times as possible, the way you'd type `command file1 file2 file3`. It's much faster when there are many files.

```console verify=output
$ cd "$(mktemp -d)"
$ truncate -s 2M big.iso
$ find . -name big.iso -exec stat -c '%s %n' {} \;
2097152 ./big.iso
```

A typical clean-up job lists first, then deletes:

```bash
find ~/lessons -name '*.bak' -mtime +30
find ~/lessons -name '*.bak' -mtime +30 -delete
```

The `+` form of `-exec` suits commands that accept many files, such as copying all of them into one folder:

```bash
find ~/lessons -name '*.pdf' -exec cp -t ~/pdfs {} +
```

(`cp -t folder` names the destination first, so that the files `find` adds can come last.)

> [!WARNING]
> `find` reads its expression from left to right, and `-delete` acts the moment it's reached. `find . -delete -name '*.tmp'` deletes **everything** under `.`, because the test comes too late. Always put the tests first, and run the command once without `-delete` to see what it would remove.

::exercise[clear-old-logs]

## locate: searching an index

`find` reads the directories every time, which is thorough but can be slow on a big disk. `locate` (on Ubuntu, provided by the `plocate` package) answers almost instantly because it searches an **index** of every file name, stored in `/var/lib/plocate/plocate.db`. The catch is that the index is only as fresh as its last rebuild: `updatedb` creates it, and files created since then don't show up, while deleted ones still do.

> [!LIMITATION]
> `locate` isn't installed in this course's environment, and the container can't download packages beyond a few prepared ones, so typing `locate` gives `command not found`. Use `find` here. On your own Ubuntu machine, `sudo apt install plocate` adds it, and `sudo updatedb` refreshes the index.

## Locating commands: which and type

When you type a command name, bash looks for a program file with that name in each directory listed in the `PATH` variable, from left to right, and runs the first one it finds:

```console verify=output
$ echo $PATH
/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
$ which ls
/usr/bin/ls
```

`which` repeats that search and prints the path it finds; `which -a` prints every match. But `which` only knows about files. Bash also has aliases and builtins, which come first, and only `type` sees everything bash would consider. With `-a` it lists all of them, in the order bash tries them:

```console verify=output
$ type -a ls
ls is aliased to `ls --color=auto'
ls is /usr/bin/ls
ls is /bin/ls
$ type -a echo
echo is a shell builtin
echo is /usr/bin/echo
echo is /bin/echo
```

So typing `ls` runs the alias, which calls the program `/usr/bin/ls`. The second match, `/bin/ls`, is the same file: `/bin` is a symbolic link to `usr/bin`, and both directories are in `PATH`. And `echo` is a builtin, even though a program called `echo` also exists; `which echo` would point you at the program, which isn't what bash runs.

::exercise[echo-program]

## What you learned

- `find start tests actions` walks a tree; `-name`, `-iname` and `-type` select by name and type, and patterns must be quoted.
- `-size +1M` finds big files, but sizes are rounded up, so `-size -1M` only matches empty files.
- `-mtime` counts whole days (`+1` means at least two), and `-mmin` minutes.
- `-delete` and `-exec … {} \;` or `{} +` act on the results; test without `-delete` first.
- `locate` searches a prebuilt index; `which` finds program files in `PATH`, and `type -a` also shows aliases and builtins.
