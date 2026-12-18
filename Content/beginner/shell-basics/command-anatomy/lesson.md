# Commands, options and arguments

Almost every command line has the same shape. Once you can see that shape, unfamiliar commands stop looking like noise.

## The shape of a command

```bash
ls -l /etc
```

The shell splits the line into **words** wherever there are spaces, and then:

- the first word, `ls`, is the **command** to run;
- words starting with a dash, like `-l`, are **options**, which change *how* the command behaves;
- the remaining words, like `/etc`, are **arguments**, which tell the command *what* to work on.

So this line asks `ls` to list the contents of `/etc` in the long format.

## Short and long options

Most commands accept two spellings of the same option:

- A **short option** is one dash and one letter: `-a`.
- A **long option** is two dashes and a word: `--all`.

These two commands do the same thing: list everything in your home directory, including hidden files, whose names start with a dot.

```bash
ls -a ~
ls --all ~
```

Short options can be combined behind a single dash, so `ls -l -a` and `ls -la` are the same command. Long options are easier to read in scripts, and short ones are quicker to type.

## Options that take a value

Some options need a value. `head` prints the first lines of a file, and `-n` says how many:

```console verify=output
$ head -n 3 /etc/passwd
root:x:0:0:root:/root:/bin/bash
daemon:x:1:1:daemon:/usr/sbin:/usr/sbin/nologin
bin:x:2:2:bin:/bin:/usr/sbin/nologin
```

The long form writes the value with an equals sign: `head --lines=3 /etc/passwd`. Don't worry about what those lines mean yet: `/etc/passwd`, the list of accounts, gets its own lesson later.

## Arguments with spaces: quoting

Because the shell splits at spaces, a file name that contains a space needs protecting. `printf '[%s]\n'` is a neat way to see how the shell split your words: it prints each argument it receives between brackets, one per line.

```console verify=output
$ printf '[%s]\n' my notes.txt
[my]
[notes.txt]
$ printf '[%s]\n' "my notes.txt"
[my notes.txt]
$ printf '[%s]\n' my\ notes.txt
[my notes.txt]
```

Without quotes, `my notes.txt` becomes two arguments. You can keep it as one in three ways:

- **double quotes**: `"my notes.txt"`;
- **single quotes**: `'my notes.txt'`;
- a **backslash** before the space: `my\ notes.txt`.

> [!WARNING]
> This matters most with commands that delete things. `rm my notes.txt` tries to remove two files called `my` and `notes.txt`, which may not be what you meant.

::exercise[space-in-name]

## When an option changes everything

`mkdir` makes a directory. By default it refuses to create a directory whose parent doesn't exist:

```bash
mkdir ~/lessons/command-anatomy/a/b/c
```

That fails with `No such file or directory`, because `a` and `b` don't exist yet. The `-p` option, long form `--parents`, tells `mkdir` to create any missing parents along the way. It also stays quiet if the directory already exists. To see all of a command's options, ask it for help:

```bash
mkdir --help
```

::exercise[nested-folders]

## What you learned

- A command line is a command, then options, then arguments, all separated by spaces.
- Options come in short (`-p`) and long (`--parents`) forms, and some options take a value.
- Quotes or a backslash keep a space inside one argument.
