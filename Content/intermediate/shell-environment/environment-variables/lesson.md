# Environment variables

Every program on Linux starts with a small list of `name=value` settings handed down by whoever started it: where your home directory is, what kind of terminal you have, and where to look for commands. That list is the **environment**. In this lesson you'll see how bash keeps its own variables, how some of them become part of the environment, and how `PATH` decides which program runs when you type a name.

## Shell variables

Assign a variable by writing the name, an equals sign and the value, with **no spaces** around the `=`. Read it back with a `$` in front of the name:

```console verify=output
$ FRUIT=mango
$ echo "$FRUIT"
mango
```

With spaces, `FRUIT = mango` would run a command called `FRUIT` with the arguments `=` and `mango`, and bash would answer `command not found`. The double quotes around `"$FRUIT"` keep the value in one piece if it ever contains spaces.

A variable created like this is a **shell variable**: it lives inside this one bash process and nowhere else.

## Exporting: from shell variable to environment variable

Every command you run is a new **child process**. When bash starts one, it gives the child a copy of its environment, but only the variables marked for **export**. Watch a child bash, started with `bash -c`, look for `FRUIT`:

```console verify=output
$ FRUIT=mango
$ bash -c 'echo "child sees: [$FRUIT]"'
child sees: []
$ declare -p FRUIT
declare -- FRUIT="mango"
$ export FRUIT
$ bash -c 'echo "child sees: [$FRUIT]"'
child sees: [mango]
$ declare -p FRUIT
declare -x FRUIT="mango"
```

The single quotes stop *your* shell from expanding `$FRUIT`, so the child expands it itself. Until the export, the child saw nothing. `declare -p` shows a variable with its attributes: `--` means a plain shell variable, and `-x` means it's exported.

You can assign and export in one step with `export NAME=value`, and `export -n NAME` takes the export mark away again while keeping the variable.

> [!NOTE]
> Inheritance only goes **down**, and it's a copy. A child can change its own copy, but it can never change its parent's variables. That's why a script that sets a variable can't change the shell you ran it from.

## Seeing the environment: env and printenv

`env` with no arguments prints the whole environment, one `name=value` per line, and `printenv` does the same. `printenv` can also print just the variables you name:

```console verify=output
$ printenv HOME TERM
/home/learner
xterm-256color
```

Run `env` on its own to see the full list. You'll find `HOME`, `PATH`, `TERM` and `LANG` among others. Shell variables that you haven't exported never appear there, because `env` is a separate program and only sees what it inherited. To list *every* variable bash knows, exported or not, use `declare -p`; its output is long.

> [!TIP]
> By convention, environment variables have UPPERCASE names. Use lowercase names for your own throwaway shell variables, so that you never overwrite an important one such as `PATH` or `HOME` by accident.

## Setting a variable for one command

Put assignments in front of a command, and bash places them in **that command's environment only**:

```console verify=output
$ GREETING=hello bash -c 'echo "child sees: [$GREETING]"'
child sees: [hello]
$ echo "shell sees: [$GREETING]"
shell sees: []
```

This is handy for one-off changes, such as running a single command with a different language setting, without touching your shell.

::exercise[export-to-child]

## PATH: where commands come from

When you type a command name without a slash, bash looks for a program of that name in each directory listed in `PATH`, **from left to right**, and runs the first one it finds. The directories are separated by colons:

```console verify=output
$ echo "$PATH" | tr ':' '\n'
/usr/local/sbin
/usr/local/bin
/usr/sbin
/usr/bin
/sbin
/bin
```

`type -a` shows every match in that order, and the first line is the one that runs. Because the search stops at the first hit, **order matters**. Here a home-made `date` goes in a folder that's then put at the *front* of `PATH`:

```console verify=output
$ mkdir -p ~/lessons/environment-variables/demo
$ printf '#!/bin/sh\necho "this is not the real date"\n' > ~/lessons/environment-variables/demo/date
$ chmod +x ~/lessons/environment-variables/demo/date
$ PATH="$HOME/lessons/environment-variables/demo:$PATH"
$ type -a date
date is /home/learner/lessons/environment-variables/demo/date
date is /usr/bin/date
date is /bin/date
$ date
this is not the real date
```

The folder in front won. That's useful when you deliberately want your own version of a tool, and dangerous when it happens by accident. The safer habit for adding your own command folder is to put it at the **end**, so system commands keep priority:

```bash
PATH="$PATH:$HOME/bin"
```

`PATH` is already exported, because bash inherited it, so a new value automatically reaches every child. You don't need `export`, although it does no harm.

The classic mistake is to forget the old value. `PATH=~/bin` *replaces* the whole list, and suddenly `ls`, `cat` and almost everything else are "not found". You can watch it happen safely in a throwaway child shell:

```console verify=output exit=127
$ bash -c 'PATH=/nowhere; ls'
bash: line 1: ls: command not found
```

> [!WARNING]
> If you break `PATH` in your own terminal, start a fresh shell by its full path, `/bin/bash -l`, or type `exit` and reconnect. The broken value only ever lived in that one shell.

::exercise[extend-path]

## Making it last

Everything you set in this lesson lives only in the shell where you typed it. Close the terminal and it's gone, because the next shell starts with a fresh environment. To keep a setting, you put the assignment in one of the **startup files** that bash reads when it starts, such as `~/.profile` or `~/.bashrc`. Which file runs when is the subject of the next lesson.

## What you learned

- `NAME=value` creates a shell variable, and `export` makes it an environment variable that child processes inherit as a copy.
- `declare -p` shows whether a variable is exported (`-x`), and `env` and `printenv` show the environment.
- `NAME=value command` sets a variable for one command only.
- `PATH` is searched left to right and the first match wins, so extend it with `PATH="$PATH:dir"` and never replace it.
