# Startup files

Each time bash starts, it quietly runs commands from a few files before it shows you a prompt. Those **startup files** are where your aliases, your prompt and your environment variables come from, and where you put your own settings to make them last. The catch is that bash doesn't always read the same files: it depends on what *kind* of shell is starting.

## Two questions: login, and interactive

The bash manual sorts shells along two independent lines:

- A **login shell** is the first shell of a session: the one you get when you log in at a console, over SSH, with `su -`, or when a program starts bash with the `-l` (`--login`) option. The terminal in this app runs `bash -l`, so yours is a login shell.
- An **interactive shell** reads commands from you at a terminal and shows a prompt. A shell running a script, or a single command with `bash -c`, is **non-interactive**.

bash can tell you which kind it is. The `login_shell` option is on only in a login shell:

```console verify=output exit=1
$ shopt login_shell
login_shell    	on
$ bash -c 'shopt login_shell'
login_shell    	off
```

The second shell was started with `bash -c`, so it's neither a login shell nor interactive. An interactive shell has an `i` in the special parameter `$-`, which is how startup files test for it.

## Which files bash reads

This is the rule from the INVOCATION section of `man bash`, as built for Ubuntu:

| Kind of shell | Files bash reads |
|---|---|
| Login (interactive, or started with `-l`) | `/etc/profile`, then the **first** of `~/.bash_profile`, `~/.bash_login` and `~/.profile` that exists. At exit: `~/.bash_logout` |
| Interactive, not login | `/etc/bash.bashrc`, then `~/.bashrc` |
| Non-interactive (scripts, `bash -c`) | none, unless the variable `BASH_ENV` names a file |

You don't have to take the table on trust. `strace` lists the system calls a program makes, and `openat` is the one that opens files, so you can watch bash look for its startup files. `ENOENT` means the file doesn't exist; a number such as `3` means it was opened.

```console verify=output
$ strace -e trace=openat bash -lc exit 2>&1 | grep -E 'profile"|bashrc|bash_(login|logout)'
openat(AT_FDCWD, "/etc/profile", O_RDONLY) = 3
openat(AT_FDCWD, "/home/learner/.bash_profile", O_RDONLY) = -1 ENOENT (No such file or directory)
openat(AT_FDCWD, "/home/learner/.bash_login", O_RDONLY) = -1 ENOENT (No such file or directory)
openat(AT_FDCWD, "/home/learner/.profile", O_RDONLY) = 3
openat(AT_FDCWD, "/home/learner/.bashrc", O_RDONLY) = 3
openat(AT_FDCWD, "/home/learner/.bash_logout", O_RDONLY) = 3
openat(AT_FDCWD, "/etc/bash.bash_logout", O_RDONLY) = -1 ENOENT (No such file or directory)
$ strace -e trace=openat bash -ic exit 2>&1 | grep -E 'profile"|bashrc|bash_(login|logout)'
openat(AT_FDCWD, "/etc/bash.bashrc", O_RDONLY) = 3
openat(AT_FDCWD, "/home/learner/.bashrc", O_RDONLY) = 3
```

The login shell (`-l`) searched for `~/.bash_profile` and `~/.bash_login`, found neither, and settled on `~/.profile`. The interactive non-login shell (`-i`) read only the two bashrc files. Ubuntu's bash also looks for a system-wide `/etc/bash.bash_logout`, which doesn't exist here. But why did the login shell open `~/.bashrc`, which isn't in its row of the table?

## How Ubuntu ties the files together

The answer is in `~/.profile`. Ubuntu's default copy, which every new account gets from `/etc/skel`, sources `~/.bashrc` when the shell is bash:

```console verify=output
$ sed -n '12,17p' /etc/skel/.profile
if [ -n "$BASH_VERSION" ]; then
    # include .bashrc if it exists
    if [ -f "$HOME/.bashrc" ]; then
	. "$HOME/.bashrc"
    fi
fi
```

The `.` command (also spelled `source`) runs a file's commands **in the current shell**, not in a child, so everything the file sets stays set. Then the top of `~/.bashrc` checks whether the shell is interactive, and stops right away if it isn't:

```console verify=output
$ sed -n '5,9p' /etc/skel/.bashrc
# If not running interactively, don't do anything
case $- in
    *i*) ;;
      *) return;;
esac
```

So on Ubuntu, an interactive login shell reads `~/.profile` *and* `~/.bashrc`, an interactive non-login shell reads `~/.bashrc`, and a script reads neither. On the system side, `/etc/profile` does the same trick: it sources `/etc/bash.bashrc` when the shell has a prompt.

> [!WARNING]
> A common surprise: create a `~/.bash_profile`, perhaps by following a guide written for another system, and bash stops reading `~/.profile` entirely, because it reads only the first of the three that exists. Your `PATH` additions and, through `~/.profile`, your whole `~/.bashrc` vanish from login shells. If you need a `~/.bash_profile`, make its first line `. ~/.profile`.

## What goes where

The difference that matters is **inheritance**. Exported variables are copied into every child process, so they only need setting once per login. Aliases, functions, the prompt and shell options are *not* inherited, so every interactive shell has to set them up again.

- `~/.profile`: environment variables (`export EDITOR=nano`) and `PATH` changes. It runs once, when you log in, and everything you start afterwards inherits the result.
- `~/.bashrc`: aliases, functions, the prompt, history settings and `shopt` options. Every interactive bash reads it, login or not.

Keep startup files **silent**. Programs such as `scp` start shells behind the scenes, and stray output from a startup file can confuse them. That's another reason for the early `return` in Ubuntu's `~/.bashrc`.

## Applying a change

Editing a startup file doesn't change shells that are already running. Either start a new one, or load the file into the current shell with `source`:

```bash
source ~/.bashrc
```

Don't *run* it as a program (`bash ~/.bashrc`): that would read it in a child shell, which then exits and takes every setting with it. Changes to `~/.profile` only reach new **login** shells, so test them with `bash -l`, or type `exit` and reconnect to get a fresh terminal.

`EDITOR` names your preferred text editor, and programs such as `crontab -e` open it when they need you to edit something.

::exercise[editor-in-profile]

`HISTSIZE` sets how many commands bash keeps in memory for the Up arrow and `history`. It's a plain shell variable that Ubuntu's `~/.bashrc` sets to 1000, so it isn't inherited, and it has to be set in every interactive shell.

::exercise[bigger-history]

## Logging out: ~/.bash_logout

When a login shell exits, bash runs `~/.bash_logout`. Ubuntu's version clears the screen when you leave a text console, for privacy:

```console verify=output
$ cat /etc/skel/.bash_logout
# ~/.bash_logout: executed by bash(1) when login shell exits.

# when leaving the console clear the screen to increase privacy

if [ "$SHLVL" = 1 ]; then
    [ -x /usr/bin/clear_console ] && /usr/bin/clear_console -q
fi
```

`SHLVL` counts how deeply shells are nested, so `1` means this is the outermost shell.

> [!NOTE]
> Reset Lesson puts `~/.bashrc`, `~/.profile`, `~/.bash_logout`, `~/.bash_aliases`, `~/.inputrc`, `~/.bash_profile` and `~/.bash_login` back exactly as they were when you first opened this lesson, so experiment freely.

## What you learned

- A shell is a login shell or not, and interactive or not; `shopt login_shell` and `$-` tell you which.
- Login shells read `/etc/profile` and the first of `~/.bash_profile`, `~/.bash_login` and `~/.profile`; interactive non-login shells read `/etc/bash.bashrc` and `~/.bashrc`; scripts read neither.
- Ubuntu's `~/.profile` sources `~/.bashrc`, and `~/.bashrc` returns early in non-interactive shells.
- Put exported variables in `~/.profile`, and aliases, functions, the prompt and shell options in `~/.bashrc`. Load a change with `source`.
