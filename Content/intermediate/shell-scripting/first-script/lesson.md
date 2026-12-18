# Your first script

Any command you can type at the prompt, you can also save in a file and run again later with a single word. Such a file is a **shell script**, and it's how Linux administrators automate everything from backups to deployments. In this lesson you'll write scripts, make them real commands, and learn exactly what the kernel and bash do when you run one.

## A script is a text file

Your lesson folder already contains a small script. Look inside it, then hand it to bash:

```console verify=output
$ cd ~/lessons/first-script
$ cat hello.sh
#!/bin/bash
# hello.sh: a first script. Lines starting with # are comments.
echo "Hello from $0"
echo "Working directory: $PWD"
$ bash hello.sh
Hello from hello.sh
Working directory: /home/learner/lessons/first-script
```

`bash hello.sh` starts a new bash process that reads the file and runs its commands from top to bottom, exactly as if you had typed them, then exits. Inside a script, `$0` holds the name the script was started with, and `$PWD` is the current directory. Lines starting with `#` are comments, which bash ignores.

> [!TIP]
> The `.sh` extension is only a convention that helps humans. Linux doesn't care about extensions: what makes a file runnable is its permissions and its first line.

## Making it a command: the execute bit

Running `bash hello.sh` works for any readable file. To run a script *as a command*, you need the **execute permission** on it:

```console verify=output
$ cd ~/lessons/first-script
$ stat -c '%A %n' hello.sh
-rw-r--r-- hello.sh
$ ./hello.sh; echo "exit status: $?"
bash: ./hello.sh: Permission denied
exit status: 126
```

`stat -c '%A %n'` prints the permission string and the name. There's no `x` in `-rw-r--r--`, so the kernel refuses to execute the file. bash reports that with **exit status 126**, its code for "found it, but couldn't execute it". (`$?` holds the exit status of the previous command; the next lessons use it a lot.)

`chmod +x` adds the execute bit, and then the script runs like any other program:

```console verify=output
$ cd ~/lessons/first-script
$ chmod +x hello.sh
$ stat -c '%A %n' hello.sh
-rwxr-xr-x hello.sh
$ ./hello.sh
Hello from ./hello.sh
Working directory: /home/learner/lessons/first-script
$ hello.sh; echo "exit status: $?"
bash: hello.sh: command not found
exit status: 127
```

Notice the `./` in front. `./hello.sh` contains a slash, so bash runs exactly that file: `hello.sh` in `.`, the current directory. Plain `hello.sh` contains no slash, so bash searches for it in the list of directories in `PATH`, which doesn't include the current directory, and gives up with **exit status 127**, "command not found". You'll fix that properly in a moment.

## The shebang: how the kernel runs a script

When you type `./hello.sh`, bash asks the kernel to run the file with the `execve()` system call. The kernel looks at the file's first bytes to decide how:

- A compiled program starts with a binary header (on Linux, an ELF header), so the kernel loads it directly.
- A file starting with the two characters `#!`, called the **shebang**, is an *interpreter script*. The rest of that line names the program that should run it.

For `hello.sh`, the first line is `#!/bin/bash`, so the kernel actually starts `/bin/bash ./hello.sh`: the interpreter, followed by the script's path, followed by any arguments you gave. That's why `$0` printed `./hello.sh` this time.

You can watch the kernel do this. `show-args` in your folder is a "script" whose interpreter is `printf`:

```console verify=output
$ cd ~/lessons/first-script
$ cat show-args
#!/usr/bin/printf [%s]\n
$ ./show-args one "two words"
[./show-args]
[one]
[two words]
```

The kernel ran `/usr/bin/printf '[%s]\n' ./show-args one 'two words'`: the text after the interpreter's name became its first argument, then came the script's path, then your arguments. `printf` used `[%s]\n` as its format and printed every other argument in brackets.

A few details are worth knowing:

- On Linux, everything after the interpreter name is passed as **one** argument, spaces included, and the kernel reads at most 255 characters after `#!`.
- `#!/usr/bin/env bash` is a popular alternative: `env` searches your `PATH` for `bash`, which helps on systems where bash isn't in `/bin`. On Ubuntu both forms work.
- If a file has no shebang, `execve()` fails because the file isn't in a recognised format. bash then runs the file itself as a shell script, but programs that start commands through the C library's `execvp()`, such as `env`, `timeout` and `find -exec`, fall back to `/bin/sh` instead, which on Ubuntu is `dash`, a smaller shell without bash's extras. Always write the shebang.

`file` reads the shebang too:

```console verify=output
$ cd ~/lessons/first-script
$ file hello.sh
hello.sh: Bourne-Again shell script, ASCII text executable
```

> [!WARNING]
> A script saved by a Windows editor has **CRLF** line endings: every line ends with an invisible carriage return, `\r`. The kernel then looks for an interpreter called `/bin/bash\r`, which doesn't exist:
>
> ```console verify=output
> $ cd ~/lessons/first-script
> $ printf '#!/bin/bash\r\necho hi\r\n' > crlf.sh
> $ chmod +x crlf.sh
> $ cat -A crlf.sh
> #!/bin/bash^M$
> echo hi^M$
> $ ./crlf.sh; echo "exit status: $?"
> bash: ./crlf.sh: cannot execute: required file not found
> exit status: 127
> ```
>
> `cat -A` shows the carriage returns as `^M` and each line end as `$`. The message blames a missing file even though `crlf.sh` is right there: it's the *interpreter* that's missing. `sed -i 's/\r$//' crlf.sh` removes the carriage returns.

::exercise[greet-script]

## PATH: how bash finds commands

When a command name contains no slash, bash looks for it in this order: shell functions, builtins, and then every directory listed in the `PATH` variable, from left to right. The first executable file with that name wins. `command -v` tells you what bash would run:

```console verify=output
$ command -v whoami
/usr/bin/whoami
```

To see the directories, print `PATH`. They're separated by colons:

```bash
echo "$PATH"
```

You'll see something like `/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin`. The current directory isn't in the list, on purpose: otherwise a malicious file called `ls` sitting in some folder would run whenever you typed `ls` there.

To make your own scripts available everywhere, put them in a directory that's on your `PATH`. Ubuntu's default `~/.profile`, which login shells read when they start, already prepares one for you:

```text
# set PATH so it includes user's private bin if it exists
if [ -d "$HOME/bin" ] ; then
    PATH="$HOME/bin:$PATH"
fi
```

So: create `~/bin`, and every login shell started *afterwards* searches it first. Your current terminal read `~/.profile` before `~/bin` existed, so it won't see it until you start a fresh login shell. The quickest way is `exec bash -l`, which replaces your shell with a new login shell in the same terminal.

> [!NOTE]
> bash remembers where it found each command, in a table you can see with `hash`. If you move a command to a different directory and bash keeps looking in the old place, `hash -r` makes it forget.

::exercise[whereami-command]

## Running versus sourcing

Running a script, as `./script` or `bash script`, starts a **new process**. That child process gets a *copy* of your shell's environment and its own current directory. Whatever it changes dies with it. `goto-tmp.sh` changes directory and sets a variable:

```console verify=output
$ cd ~/lessons/first-script
$ cat goto-tmp.sh
#!/bin/bash
# goto-tmp.sh: changes directory and sets a variable.
cd /tmp
mood=happy
echo "In the script: PWD=$PWD mood=$mood"
$ ./goto-tmp.sh
In the script: PWD=/tmp mood=happy
$ echo "In my shell: PWD=$PWD mood=$mood"
In my shell: PWD=/home/learner/lessons/first-script mood=
$ source goto-tmp.sh
In the script: PWD=/tmp mood=happy
$ echo "In my shell: PWD=$PWD mood=$mood"
In my shell: PWD=/tmp mood=happy
```

`source goto-tmp.sh` (or its short, POSIX spelling `. goto-tmp.sh`) doesn't start a new process: your **current** shell reads the file and runs its lines itself, so the `cd` and the variable stick. That's how bash loads `~/.bashrc`, and how you load files of settings into your shell. A sourced file doesn't need the execute bit or a shebang, but beware: an `exit` inside it exits *your* shell.

Going the other way, a child process only receives the variables you **export**. A plain variable stays inside your shell:

```console verify=output
$ colour=green
$ bash -c 'echo "The child sees: [$colour]"'
The child sees: []
$ export colour
$ bash -c 'echo "The child sees: [$colour]"'
The child sees: [green]
```

The single quotes stop your shell from expanding `$colour` itself, so the child bash does the expansion and shows what it received.

| You type | New process? | Needs `x` bit? | Can change your shell's directory and variables? |
|---|---|---|---|
| `./script.sh` | yes, interpreter from the shebang | yes | no |
| `bash script.sh` | yes, always bash | no | no |
| `source script.sh` or `. script.sh` | no | no | yes |

::exercise[source-env]

## What you learned

- A script is a text file of commands. Its first line, the shebang (`#!/bin/bash`), tells the kernel which interpreter to start.
- `chmod +x` makes a script executable. Exit status 126 means "found but not executable", and 127 means "command not found".
- bash looks up slash-less command names in `PATH`. `~/bin` joins your `PATH` at the next login once it exists.
- Running a script starts a child process that can't change your shell. `source` runs it inside your shell, and only exported variables reach child processes.
