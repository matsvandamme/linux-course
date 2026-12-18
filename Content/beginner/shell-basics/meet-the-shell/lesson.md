# Meet the shell

The pane on the right is a real Linux system: Ubuntu 24.04, running in a private container on your Mac. Everything you type there goes to a program called the **shell**, and in this lesson you'll learn what the shell is, how to read what it shows you, and how to run your first commands.

## Terminal, shell and prompt

Three words come up all the time, and they mean different things:

- The **terminal** is the window that shows text and sends your keystrokes along. Here, it's the pane on the right.
- The **shell** is the program inside it that reads each command you type, runs it, and shows you the result. This course uses **bash**, the Bourne Again SHell, which is Ubuntu's default shell.
- The **prompt** is the text the shell prints when it's ready for your next command.

## Reading the prompt

Your prompt looks like this:

```text
learner@linuxcourse:~$
```

Every part means something:

| Part | Meaning |
|---|---|
| `learner` | The user you're logged in as. |
| `linuxcourse` | The name of the computer, its *host name*. |
| `~` | The directory you're in. `~` is short for your home directory. |
| `$` | You're an ordinary user. When you work as the administrator, *root*, the shell shows `#` instead. |

The prompt updates as you work. When you move to another directory later in this module, the `~` part changes with you.

## Your first commands

Click in the terminal, type a command and press Return. Try these three:

```console verify=output
$ whoami
learner
$ hostname
linuxcourse
$ echo Hello, Linux
Hello, Linux
```

`whoami` prints your user name and `hostname` prints the computer's name, the same two names you saw in the prompt. `echo` prints back whatever you give it, which sounds useless but turns out to be handy in scripts.

Some commands give a different answer every time. `date` prints the current date and time:

```bash
date
```

> [!TIP]
> Every code block has a **Run** button. It types the command into the terminal for you but doesn't press Return, so you can read it first and decide.

## When something goes wrong

Linux is case-sensitive and does exactly what you type. Run a command that doesn't exist:

```bash
hellooo
```

bash replies with a message ending in `command not found`. Nothing breaks: check the spelling and try again. Two keys help when you get stuck:

- **Control-C** cancels whatever is running and gives you a fresh prompt.
- **Control-L** clears the screen, which `clear` does too.

> [!NOTE]
> If you type `exit`, the shell ends and the terminal shows **Session ended**. Press Return or click **Reconnect** to start a new one. Your files are kept.

## Creating a file with touch

The `touch` command creates an empty file when the name you give it doesn't exist yet. If the file already exists, `touch` just updates its timestamp, so it's safe to run twice.

Each lesson has its own folder for your work. This one's is `~/lessons/meet-the-shell`.

::exercise[first-file]

Commands print information, and you can use that information in the next command you type. Here's a chance to practise reading an answer and acting on it.

::exercise[name-after-host]

## What you learned

- The terminal shows text, the shell (bash) runs commands, and the prompt tells you who and where you are.
- `whoami`, `hostname`, `echo` and `date` print information.
- `touch` creates empty files.
- Control-C cancels and Control-L clears the screen.
