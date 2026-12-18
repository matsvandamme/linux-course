# Job control

Your terminal runs one command at a time in the **foreground**: while it runs, the prompt waits. **Job control** lets you juggle several: send a command to the background, pause it, bring it back, and keep it alive after you close the terminal. It's a feature of the shell, working together with the kernel's terminal driver.

## Jobs belong to the shell

Each command line you start, a single command or a whole pipeline, is a **job** to bash. bash keeps a table of its jobs, numbered from 1. That table lives inside *this* shell process: another terminal, or a new shell, has its own jobs and can't see yours. Processes and PIDs are system-wide; jobs and job numbers are not.

The terminal always has one **foreground** process group, the one that receives what you type and the keyboard's signals. Control-C sends `SIGINT` to it, and Control-Z sends `SIGTSTP`, which stops (pauses) it. Background jobs are in other process groups, so your keys don't reach them.

## Starting a job in the background: &

End a command with `&` and bash starts it in the background and gives you the prompt back at once:

```bash
sleep 100 &
```

bash prints the job number in brackets and the PID of the job's (last) process, for example `[1] 153`. `jobs` lists the shell's jobs, and `jobs -l` adds the PIDs:

```bash
jobs
jobs -l
```

The output looks like `[1]+  Running                 sleep 100 &`. The `+` marks the **current job**, the one `fg` and `bg` use when you don't name one; `-` marks the previous one.

To refer to a job, use `%` and its number (`%1`), `%+` or `%%` for the current job, `%-` for the previous one, or `%` and the start of its command (`%sleep`). Builtins that understand job specs include `fg`, `bg`, `kill`, `wait` and `disown`:

```bash
kill %1
```

> [!NOTE]
> bash tells you about finished jobs just before it shows the next prompt, with a line like `[1]+  Terminated              sleep 100`, rather than interrupting whatever you're doing.

## Suspend and resume: Control-Z, fg and bg

Start something in the foreground, then press **Control-Z**:

```bash
sleep 200
```

bash shows `^Z` and then `[1]+  Stopped                 sleep 200`. The process still exists, in state `T`, but the kernel gives it no CPU time. Now you can:

- `fg` brings the job back to the foreground. bash prints its command line and waits for it again.
- `bg` lets it continue in the **background**. bash prints `[1]+ sleep 200 &`, and `jobs` shows it as `Running`.
- `kill %1` ends it.

Both `fg` and `bg` take a job spec: `fg %2`, `bg %sleep`.

This is the fix for a classic mistake: you start a long command and forget the `&`. Don't cancel it: press Control-Z, then type `bg`.

::exercise[suspend-a-job]

::exercise[background-it]

## Background jobs and the terminal

A background job can still *write* to your terminal, which is why output may suddenly appear in the middle of your typing. It can't *read* from it, though: if a background job tries to read the keyboard, the terminal driver stops it with `SIGTTIN`. Try `cat &`: `jobs -l` then reports it as `Stopped (tty input)`. Bring it to the foreground with `fg` to type to it, and end it with Control-D.

If you try to `exit` while jobs are stopped, bash warns `There are stopped jobs.` and stays open. Exit a second time straight away, and the stopped jobs are terminated.

## Surviving the end of the terminal

When a terminal closes, or an SSH connection drops, the shell receives `SIGHUP`. Before it exits, an interactive bash sends `SIGHUP` on to all of its jobs, running or stopped, and the default action of `SIGHUP` is to terminate. So, by default, your background jobs die with the terminal. Three tools change that:

- **`nohup command &`** starts the command with `SIGHUP` ignored. If its output would go to the terminal, `nohup` appends it to a file called `nohup.out` instead (in the current directory, or your home directory if that fails), and tells you so. To choose the file yourself, redirect: `nohup command > log.txt 2>&1 &`.
- **`disown %1`** removes a job you've already started from the shell's job table, so the shell won't send it `SIGHUP`. It's the fix for "I forgot `nohup`".
- **`disown -h %1`** keeps the job in the table, so `jobs` still shows it, but marks it so it doesn't get `SIGHUP`.

You can see what `nohup` does: an ignored `SIGHUP` is bit 1 of the `SigIgn` mask in `/proc/<pid>/status`. Here `grep` reads its own status, first normally and then under `nohup` (the redirections keep `nohup` from rearranging input and output, so you see the line directly):

```console verify=output
$ grep SigIgn /proc/self/status
SigIgn:	0000000000000000
$ nohup grep SigIgn /proc/self/status </dev/null 2>&1 | cat
SigIgn:	0000000000000001
```

> [!NOTE]
> In this course, Reset Lesson ends your terminal session with `SIGHUP`, just like a closing window. `disown` leaves no trace that can be seen from outside your shell, which is why the exercise below asks for `nohup`. For long-running interactive work, a terminal multiplexer such as `tmux` (covered in the Shell environment module) is often the better tool.

::exercise[survive-the-hangup]

## What you learned

- A job is a command line started by the shell. Jobs and their numbers exist only inside that shell.
- `&` starts a job in the background; `jobs` lists jobs; `%1`, `%+` and `%-` refer to them.
- Control-Z stops the foreground job; `fg` and `bg` resume it in the foreground or the background.
- A background job that reads from the terminal is stopped with `SIGTTIN`.
- When the terminal hangs up, bash passes `SIGHUP` to its jobs; `nohup` and `disown` keep a job alive.
