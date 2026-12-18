# Aliases and functions

Some commands you type so often, or with so many options, that a shorter name would save real time. bash gives you two ways to make one: an **alias**, a simple text substitution, and a **function**, a small named piece of shell code. In this lesson you'll make both, keep them across sessions, and learn which to reach for.

## Aliases

An alias replaces the first word of a command with some other text before bash runs it. Ubuntu already defines a few. `alias` with a name shows its definition, and `type` tells you what a name is:

```console verify=output
$ alias ll
alias ll='ls -alF'
$ alias today='date +%F'
$ type today
today is aliased to `date +%F'
$ alias today
alias today='date +%F'
$ unalias today
```

So typing `ll /etc` runs `ls -alF /etc`: bash swapped `ll` for its text and kept the rest of the line. `alias` on its own lists every alias, and `unalias` removes one. As with variables, there must be no spaces around the `=`, and the single quotes keep the whole replacement text together.

> [!TIP]
> To run the real command behind an alias, put a backslash in front of it: `\ls` runs plain `ls` without Ubuntu's `--color=auto`. `command ls` does the same.

## Making aliases last: ~/.bash_aliases

An alias you type at the prompt lives only in that shell. To have it in every new shell, put the definition in a file that interactive shells read. Ubuntu's `~/.bashrc` suggests a separate file for this, and loads it if it exists:

```console verify=output
$ grep -n -A2 'bash_aliases' /etc/skel/.bashrc
101:# ~/.bash_aliases, instead of adding them here directly.
102-# See /usr/share/doc/bash-doc/examples in the bash-doc package.
103-
104:if [ -f ~/.bash_aliases ]; then
105:    . ~/.bash_aliases
106-fi
107-
```

`~/.bash_aliases` doesn't exist until you create it. Keeping your additions there means `~/.bashrc` stays as Ubuntu shipped it, and your own settings are easy to find. After editing the file, load it into the current shell with `source ~/.bash_aliases`, or open a new shell.

::exercise[today-alias]

## Where aliases stop working

Aliases are a convenience for typing, and the bash manual sets clear limits on them.

**No arguments in the middle.** An alias only replaces the first word, and whatever you type after it is appended to the end. There's no way to use an argument twice or put it inside the replacement.

**Expanded when read, not when run.** bash reads a whole line before running any of it, so an alias defined on a line can't be used later on that same line. Put each alias definition on its own line.

**Interactive shells only.** A script doesn't read `~/.bashrc`, so it never gets your aliases, not even Ubuntu's `ll`. And even an alias defined inside a script isn't expanded there, unless the script first runs `shopt -s expand_aliases`:

```console verify=output exit=127
$ bash -c 'll'
bash: line 1: ll: command not found
```

## Functions

A function gives a name to a group of commands. Its arguments arrive as `$1`, `$2` and so on, and `"$@"` stands for all of them. Here `${1:-stranger}` means "the first argument, or `stranger` if there isn't one":

```console verify=output
$ greet() { echo "Hello, ${1:-stranger}!"; }
$ greet
Hello, stranger!
$ greet Ada
Hello, Ada!
$ type greet
greet is a function
greet ()
{
    echo "Hello, ${1:-stranger}!"
}
$ declare -F greet
greet
```

On one line, the body needs spaces inside the braces and a `;` before the closing `}`. Written over several lines, as in a file, it needs neither. `type` prints the function's code, as does `declare -f greet`; `declare -F` lists only names, and `unset -f greet` removes the function.

## Functions run in your shell

A function runs **inside the current shell**, not in a child process. That's the crucial difference from a script, and it means a function can change your shell's state, such as its current directory or its variables:

```console verify=output
$ printf 'cd /tmp\n' > ~/lessons/aliases-and-functions/go-tmp.sh
$ bash ~/lessons/aliases-and-functions/go-tmp.sh
$ pwd
/home/learner
$ gotmp() { cd /tmp; }
$ gotmp
$ pwd
/tmp
```

The script changed directory in its own child shell, which then exited, so nothing happened to yours. The function moved you. Functions are kept in your startup files just like aliases, and `~/.bash_aliases` is a fine home for them too.

::exercise[mkcd-function]

## Alias or function?

The manual's own advice is that "for almost every purpose, aliases are superseded by shell functions". In practice:

| Use an alias when | Use a function when |
|---|---|
| you only want a shorter name, or default options, for one command (`ll`, `ls --color=auto`) | you need arguments anywhere other than at the end |
| | you need several commands, a condition or a loop |
| | it must change the current shell, such as `cd` or setting variables |

Neither reaches your scripts. If a script needs the same logic, put the logic in the script itself, or make it a separate program in a folder on your `PATH`.

## What you learned

- `alias name='text'` swaps the first word for the text; `alias`, `type` and `unalias` inspect and remove aliases.
- Ubuntu's `~/.bashrc` sources `~/.bash_aliases`, the place to keep your aliases and functions.
- Aliases take no arguments in the middle, only work in interactive shells, and are expanded when a line is read.
- Functions take arguments (`$1`, `"$@"`), run in the current shell, and are shown by `type` and `declare -f`.
