# Getting help

Nobody remembers every option of every command. Experienced Linux users look things up constantly, and the system ships with everything you need to do that, even without the internet.

## Quick help with --help

Most commands print a short summary of their options when you add `--help`:

```bash
mkdir --help
```

It's the quickest way to answer "what was that option called again?".

## The manual: man

For the full story, read the command's **manual page**:

```bash
man ls
```

The page opens in a *pager*, a program for reading long text one screen at a time. These keys get you around:

| Key | Action |
|---|---|
| Space or `f` | Next page |
| `b` | Previous page |
| `/word` then Return | Search forward for *word* |
| `n` | Next search match |
| `h` | Help for the pager |
| `q` | Quit and return to the prompt |

Every manual page follows the same layout: **NAME**, **SYNOPSIS** (how to call the command, with optional parts in square brackets), **DESCRIPTION** and usually **EXAMPLES** and **SEE ALSO**.

### Manual sections

The manual is split into numbered sections, because one name can mean several things:

| Section | Contents |
|---|---|
| 1 | Executable programs or shell commands |
| 2 | System calls (functions provided by the kernel) |
| 3 | Library calls (functions within program libraries) |
| 4 | Special files (usually found in `/dev`) |
| 5 | File formats and conventions |
| 6 | Games |
| 7 | Miscellaneous, including conventions |
| 8 | System administration commands (usually only for root) |
| 9 | Kernel routines (non-standard) |

`passwd`, for example, is both a command (section 1) and a file format (section 5). Put the section number before the name to choose one:

```bash
man 1 passwd
man 5 passwd
```

Without a number, `man` searches the sections in a fixed order and shows the first match, which is why `man passwd` shows the command.

::exercise[file-format-section]

## Searching the manuals

When you don't know a command's name, search the one-line descriptions of every manual page. `man -k` and `apropos` are the same search:

```bash
man -k directory
apropos directory
```

`whatis` goes the other way: it shows the one-line description of a name you already know.

```bash
whatis ls
```

::exercise[find-by-description]

## Builtins, aliases and programs

Not every command is a separate program on disk. Some are **builtins**, part of bash itself, and they have no manual page of their own. `type` tells you what a name really is:

```console verify=output
$ type cd
cd is a shell builtin
$ type ls
ls is aliased to `ls --color=auto'
$ type cat
cat is /usr/bin/cat
```

So `cd` is built into bash; `ls` is an **alias**, a shortcut Ubuntu's default settings define so that listings are coloured; and `cat` is a program in `/usr/bin`. If you've already run a program in the current session, `type` may say it is *hashed*: bash remembered where it found it.

For builtins, use bash's own `help`:

```bash
help cd
```

::exercise[spot-the-builtins]

## What you learned

- `--help` gives a quick summary, and `man` gives the full manual. Press `q` to quit, `/` to search.
- The manual has numbered sections, and `man 5 passwd` picks one.
- `man -k` (or `apropos`) searches by description, and `whatis` describes a name.
- `type` shows whether a name is a builtin, an alias or a program, and `help` documents builtins.
