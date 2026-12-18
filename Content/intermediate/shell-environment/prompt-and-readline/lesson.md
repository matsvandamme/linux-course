# Prompt and readline

You look at your prompt thousands of times a day, and you type every command through bash's line editor. Both are yours to configure. The prompt comes from a variable, `PS1`, and the line editor is a library called **readline**, which has its own settings file, `~/.inputrc`.

## PS1 and its escapes

Before reading each command, bash prints the value of `PS1`, after replacing special **backslash escapes** in it. The most useful ones:

| Escape | Shows |
|---|---|
| `\u` | your user name |
| `\h` | the host name, up to the first dot |
| `\w` | the current directory, with your home shortened to `~` |
| `\W` | only the last part of the current directory |
| `\$` | `#` if you're root, otherwise `$` |
| `\A` | the time as HH:MM (24-hour) |
| `\n` | a new line |

You can try a prompt without committing to it: `${PS1@P}` expands a variable exactly the way bash expands a prompt, so `echo` shows the result.

```console verify=output
$ PS1='\u@\h:\w\$ '
$ echo "${PS1@P}"
learner@linuxcourse:~$
$ cd /usr/share/doc
$ echo "${PS1@P}"
learner@linuxcourse:/usr/share/doc$
$ PS1='\u@\h:\W\$ '
$ echo "${PS1@P}"
learner@linuxcourse:doc$
```

The single quotes matter: they keep the backslashes for bash's prompt expansion. When you assign `PS1` at the prompt, the very next prompt changes. Close the shell and it's back to normal.

## Colours, and why \[ \] matter

Terminals change colour when they receive an **escape sequence**: the escape character, written `\e`, then `[`, some numbers and `m`. `\e[1;32m` switches to bold green, and `\e[0m` resets to normal. Other codes are `31` red, `33` yellow, `34` blue and `36` cyan.

These sequences take up no space on the screen, but readline, which draws your command line, can't know that. It counts every character of the prompt to work out where the cursor is. So each invisible sequence must be wrapped in `\[` and `\]`, which tell readline "this part has zero width":

```console verify=output
$ PS1='\[\e[1;32m\]\u\[\e[0m\]:\W\$ '
$ echo "${PS1@P}" | cat -v
^A^[[1;32m^Blearner^A^[[0m^B:~$
```

`cat -v` makes the invisible bytes visible: `^[` is the escape character, and `\[` and `\]` turned into the markers `^A` and `^B` that readline uses to skip the colour codes when it measures the prompt.

> [!WARNING]
> Forget the `\[ \]` and the prompt still *looks* right, but readline thinks it's wider than it is. Long commands then wrap onto the same line, and editing with the arrow keys or the history puts the cursor in the wrong place. If your command line ever garbles itself like that, check your `PS1` for unwrapped escape codes.

## Ubuntu's prompt

Your current prompt is set in `~/.bashrc`. Ubuntu's default chooses between a coloured and a plain version, then prefixes a sequence that sets the terminal window's title:

```console verify=output
$ grep -n "PS1=" /etc/skel/.bashrc
60:    PS1='${debian_chroot:+($debian_chroot)}\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[00m\]\$ '
62:    PS1='${debian_chroot:+($debian_chroot)}\u@\h:\w\$ '
69:    PS1="\[\e]0;${debian_chroot:+($debian_chroot)}\u@\h: \w\a\]$PS1"
```

`\033` is another way to write the escape character, and every colour code sits inside `\[ \]`. `${debian_chroot:+...}` adds a label only inside a chroot, so you never see it here. To use your own prompt, add a `PS1=` line at the **end** of `~/.bashrc`, so that it runs after Ubuntu's and wins.

::exercise[custom-prompt]

## readline and ~/.inputrc

readline handles everything you do while typing a command: the cursor keys, Control-A and Control-E, Tab completion and history search. Its settings live in an **inputrc** file. readline uses the file named by the variable `INPUTRC`; if that isn't set, it reads `~/.inputrc`; and only if that doesn't exist does it fall back to the system-wide `/etc/inputrc`.

That fallback has a catch. As soon as you create `~/.inputrc`, `/etc/inputrc` is **no longer read**, and you lose the extra key bindings Ubuntu put there. `bind -q` lists the keys bound to a readline command. Compare your shell with a child that reads no inputrc at all:

```console verify=output
$ bind -q beginning-of-line
beginning-of-line can be invoked via "\C-a", "\eOH", "\e[1~", "\e[H".
$ INPUTRC=/dev/null bash -ic 'bind -q beginning-of-line' 2>/dev/null
beginning-of-line can be invoked via "\C-a", "\eOH", "\e[H".
```

`"\e[1~"`, the Home key on some terminals, comes from `/etc/inputrc`. To keep it, start your own file with an `$include` line, then add your settings:

```text
$include /etc/inputrc
set completion-ignore-case on
```

`completion-ignore-case` makes Tab completion ignore upper and lower case, so `cd ~/doc` Tab can complete `~/Documents`. Another favourite is `set show-all-if-ambiguous on`, which lists the choices on the first Tab instead of the second.

## Inspecting readline with bind

bash's `bind` builtin talks to readline in the running shell:

- `bind -v` lists every readline variable and its value;
- `bind -p` lists every key binding, in the same format as an inputrc file;
- `bind -q name` shows which keys run one command;
- `bind 'set name value'` changes a setting in this shell only;
- `bind -f ~/.inputrc` re-reads a file, and so does the key sequence Control-X Control-R.

```console verify=output
$ bind -v | grep completion-ignore-case
set completion-ignore-case off
$ bind 'set completion-ignore-case on'
$ bind -v | grep completion-ignore-case
set completion-ignore-case on
```

> [!NOTE]
> readline isn't only bash's. Other programs built on it read the same `~/.inputrc`, which is why the file's syntax is readline's, not bash's. To keep a setting for bash alone, put it between `$if Bash` and `$endif`.

::exercise[inputrc-ignore-case]

## What you learned

- `PS1` sets the prompt; `\u`, `\h`, `\w`, `\W` and `\$` are its most useful escapes, and `${PS1@P}` previews it.
- Colour codes (`\e[...m`) must be wrapped in `\[ \]` so that readline measures the prompt correctly.
- readline reads `$INPUTRC`, else `~/.inputrc`, else `/etc/inputrc`; begin `~/.inputrc` with `$include /etc/inputrc`.
- `bind -v`, `bind -p` and `bind -q` show readline's settings and key bindings.
