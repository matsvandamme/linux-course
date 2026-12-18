# Signals

So far you've stopped processes with a bare `kill`. Behind it is one of the oldest mechanisms in Unix: **signals**. A signal is a small notification the kernel delivers to a process: "the user pressed Control-C", "your terminal hung up", "please terminate". Knowing which signal to send, and what the process will do with it, is the difference between shutting a program down cleanly and pulling the plug.

## What a signal is

A signal is just a number with a name. It carries no message, only "this event happened". It can come from the kernel itself (a program touched memory it doesn't own), from the terminal (you pressed Control-C), or from another process that calls `kill`. The kernel delivers it, and the receiving process reacts in one of three ways:

- the **default action** for that signal;
- **ignore** it;
- **catch** it: run a function of its own, called a *signal handler*, and then carry on.

The default actions are:

| Action | Meaning |
|---|---|
| Term | Terminate the process |
| Core | Terminate and write a core dump (a snapshot of its memory, for debugging) |
| Stop | Pause the process |
| Cont | Resume it if it was paused |
| Ign | Do nothing |

## The signals you'll use

| Signal | Number | Default | Sent when |
|---|---|---|---|
| `SIGHUP` | 1 | Term | The terminal hangs up. Many daemons treat it as "reload your configuration". |
| `SIGINT` | 2 | Term | You press Control-C: *interrupt* |
| `SIGQUIT` | 3 | Core | You press Control-Backslash |
| `SIGKILL` | 9 | Term | Someone wants the process gone, no questions asked |
| `SIGTERM` | 15 | Term | The polite "please terminate", and what `kill` sends by default |
| `SIGCONT` | 18 | Cont | Resume a stopped process |
| `SIGSTOP` | 19 | Stop | Pause, unconditionally |
| `SIGTSTP` | 20 | Stop | You press Control-Z: *terminal stop* |

The numbers above are the ones Linux uses on x86 and ARM; a few signals have other numbers on other architectures, so prefer the names. `kill -l` lists them all, and translates in both directions:

```console verify=output
$ kill -l TERM
15
$ kill -l 9
KILL
```

## Catching and ignoring

A program decides for itself how to handle most signals. In a bash script, `trap` installs a handler. This one-liner catches `SIGTERM`, sends it to itself, and survives:

```console verify=output
$ bash -c 'trap "echo got SIGTERM, cleaning up" TERM; kill -TERM $$; echo still running'
got SIGTERM, cleaning up
still running
```

Real programs use this to save their work, remove temporary files or finish the current request before exiting. That's why `SIGTERM` is the right first choice: it gives the process a chance to clean up.

A process can also ignore a signal (`trap "" TERM` in bash). The kernel records ignored signals in `/proc/<pid>/status`, on the `SigIgn` line, as a hexadecimal bit mask: the lowest bit is signal 1, the next is signal 2, and so on. `SigIgn: 0000000000000000` means nothing is ignored; anything else means the process has chosen not to hear some signals.

### Two signals nobody can catch

`SIGKILL` and `SIGSTOP` can't be caught, blocked or ignored. The kernel acts on them directly, without asking the process: `SIGKILL` removes it, `SIGSTOP` freezes it. That guarantee is the whole point: whatever a program does with its handlers, the administrator always has a way to stop it. Try to trap `SIGKILL`:

```bash
bash -c 'trap "echo caught it" KILL; kill -KILL $$; echo survived'
```

Neither message appears. Your shell reports `Killed`, and `echo $?` straight afterwards prints 137.

The price of `SIGKILL` is that the process gets no chance to clean up: half-written files stay half-written and temporary files stay behind. Use it only when `SIGTERM` doesn't work.

### Reading the exit status

When a process is ended by a signal, the shell reports an exit status of 128 plus the signal number: 143 for `SIGTERM`, 137 for `SIGKILL`, 130 for `SIGINT`. It's a quick way to tell *how* something died:

```console verify=output
$ bash -c 'sleep 100 & kill $!; wait $!; echo "exit status $?"'
exit status 143
```

Here `$!` is the PID of the last background command, and `wait` waits for it and returns its status.

## Sending signals: kill

`kill` sends a signal to PIDs. Without an option it sends `SIGTERM`. These three lines all send `SIGKILL`:

```bash
kill -9 1234
kill -KILL 1234
kill -s SIGKILL 1234
```

`kill` is a bash builtin (it also understands job numbers such as `%1`, see the next lesson); `/usr/bin/kill` from procps does the same job.

You may signal only your own processes. More precisely, your user ID must match the target's, unless you have the `CAP_KILL` capability, which root has, even in this container. So `sudo kill` works on any process, while as yourself:

```console verify=output exit=1
$ kill 1
bash: kill: (1) - Operation not permitted
```

> [!WARNING]
> Don't send signals to PID 1 with `sudo`. tini passes them on to its child, and when that child ends, tini ends and the whole container stops.

## Finding and signalling by name: pgrep, pkill, killall

Looking up a PID and then typing it is slow and error-prone. `pgrep` finds PIDs by name, and `pkill` signals them directly. They take the same selection options:

| Option | Meaning |
|---|---|
| `-x` | Match the whole name exactly, not just part of it |
| `-f` | Match against the full command line, not just the program name |
| `-u user` | Only that user's processes |
| `-l` / `-a` | (`pgrep` only) show the name / the full command line next to each PID |

```console verify=output
$ pgrep -l -x tini
1 tini
```

```bash
pkill -x cruncher
pkill -HUP -x greeter
```

Without `-x`, the name is a pattern that only has to appear somewhere: `pgrep sh` also matches `bash`. The name compared is the short program name, which the kernel limits to 15 characters, so use `-f` for long names.

`killall` (from psmisc) signals every process with exactly the given name, and complains if there's none:

```bash
killall -TERM cruncher
```

> [!TIP]
> Make a habit of running `pgrep` with the same pattern before `pkill`. It shows you exactly what you're about to signal.

## Choosing the right signal

1. Start with `SIGTERM` (plain `kill` or `pkill`). Give the process a few seconds to tidy up.
2. If it's still there, it's ignoring or stuck: use `SIGKILL`.
3. For a daemon that should reread its configuration, send `SIGHUP`, if its documentation says it supports that.
4. `SIGINT` is what Control-C sends to the foreground program; you rarely send it by hand.

A process in state `D` (uninterruptible sleep) can't act on any signal, not even `SIGKILL`, until the operation it's waiting for finishes. And a zombie is already dead, as you saw in the first lesson.

::exercise[stop-the-runaway]

::exercise[kill-the-stubborn]

::exercise[reload-with-hup]

## What you learned

- A signal is a numbered notification from the kernel. The process takes the default action, ignores it, or catches it with a handler.
- `SIGTERM` (15) asks politely and is the default; `SIGKILL` (9) can't be caught and gives no chance to clean up.
- `SIGINT` is Control-C, `SIGHUP` is a hang-up and, for many daemons, "reload".
- `kill` sends signals by PID; `pgrep`, `pkill` and `killall` work by name.
- A status of 128 + *n* means the process was ended by signal *n*.
