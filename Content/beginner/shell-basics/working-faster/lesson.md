# Working faster

Typing long names and repeating commands gets old fast. bash has tools that do most of the typing for you: **completion**, **history** and **line-editing shortcuts**. A few minutes learning them pays off for as long as you use Linux.

## Tab completion

Type the start of a command, file or directory name and press **Tab**. If only one name fits, bash finishes it. If several fit, bash completes as far as they agree and stops. Press **Tab** twice to list the candidates, type a few more letters, and press Tab again.

Try it in your home directory:

```bash
ls ~/less
```

Press Tab after `less` instead of Return, and bash completes `lessons/`. Ubuntu also installs **bash-completion**, which teaches Tab about many commands' options and arguments.

> [!TIP]
> Completion also prevents typos: if Tab won't complete a name, it probably doesn't exist, so check before pressing Return.

::exercise[tab-into-it]

## History

bash remembers the commands you run:

- **Up** and **Down** step through earlier commands. Edit the one you land on, or press Return to run it again.
- `history` lists recent commands with numbers.
- `!!` runs the previous command again, and `!42` runs number 42 from the list.
- **Control-R** searches backwards: start typing any part of an old command and bash shows the latest match (`(reverse-i-search)`). Press Control-R again for older matches, Return to run it, or Control-G to give up.

> [!NOTE]
> Ubuntu's default settings keep the last 1000 commands in memory (`HISTSIZE`) and 2000 in `~/.bash_history` (`HISTFILESIZE`). Because of `HISTCONTROL=ignoreboth`, a command typed with a leading space, or an exact repeat of the previous command, isn't saved, which is handy when a command contains a secret.

::exercise[run-it-again]

## Line-editing shortcuts

These keys work at any bash prompt, and in many other programs:

| Keys | Action |
|---|---|
| Control-A | Jump to the start of the line |
| Control-E | Jump to the end of the line |
| Control-U | Cut from the cursor back to the start of the line |
| Control-K | Cut from the cursor to the end of the line |
| Control-W | Cut the word before the cursor |
| Control-Y | Paste the last thing you cut |
| Control-L | Clear the screen, keeping the current line |
| Control-C | Abandon the line or stop the running command |

A common move: you've typed a long command and realise you need something else first. Press Control-A, then Control-K to cut the whole line. Run the other command, then press Control-Y to paste the line back.

## What you learned

- Tab completes names, and Tab Tab lists the choices.
- Up/Down, `history`, `!!` and Control-R bring back earlier commands.
- Control-A/E move, Control-U/K/W cut, Control-Y pastes, and Control-L clears.
