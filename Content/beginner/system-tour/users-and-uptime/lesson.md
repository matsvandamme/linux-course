# Who is here and for how long?

A Linux machine is usually shared and usually left running for weeks. When you log in to one, two questions come up straight away: how long has it been running and how busy is it, and who else is using it? This lesson answers both, and is honest about what a container can and can't show you.

## How long has it been up?

`uptime` prints one line with four pieces of information:

```bash
uptime
```

Reading it from left to right:

| Part | Meaning |
|---|---|
| A time, such as `14:05:31` | The current time of day. |
| `up` and a duration | How long the system has been running since it booted: minutes, hours and minutes, or days. |
| A number of `user`s | How many login sessions are open right now. |
| `load average:` and three numbers | How busy the system has been over the last 1, 5 and 15 minutes. |

Two options give you one piece at a time:

```bash
uptime -p
uptime -s
```

- `-p` (*pretty*) prints the duration in words, such as `up 2 hours, 5 minutes`.
- `-s` (*since*) prints the date and time the system booted, in the form `2026-12-18 09:41:07`.

`uptime` doesn't keep a clock of its own. It asks the kernel, which counts the seconds since boot. Because the kernel here belongs to Docker Desktop's virtual machine, as you saw in the previous lesson, `uptime` measures how long **that virtual machine** has been running, not how long your container or this app has been open. It's normal for it to be longer.

::exercise[boot-time]

## What load average measures

The three numbers after `load average:` are the most misunderstood numbers on Linux, so it's worth being precise.

At any moment, every process is either sleeping (waiting for a key press, a network packet or a timer) or it wants to do work. The kernel counts the processes that are:

- **runnable**: running on a CPU right now, or ready to run and waiting for a free CPU;
- **in uninterruptible sleep**: waiting for something like a disk read that can't be interrupted.

That count is the system's *load* at that moment. Every 5 seconds the kernel samples it and folds it into three moving averages, over roughly the last 1, 5 and 15 minutes. Recent samples weigh most and older ones fade away, so the numbers rise and fall smoothly instead of jumping.

How to read them:

- **Compare with the number of CPUs.** The averages aren't divided by the number of CPUs. On a machine with one CPU, a load of 1.00 means that CPU was busy all the time. On a machine with 4 CPUs, 1.00 means three quarters of the capacity was idle. A load well above the CPU count means processes are queueing for a turn. The next lesson shows how to count CPUs.
- **Compare the three numbers with each other.** If the 1-minute figure is higher than the 15-minute figure, the load is rising. If it's lower, the system is calming down.
- **Remember the disk.** Because processes waiting for the disk count too, a high load with idle CPUs often means slow storage, not too much computing.

The kernel publishes the same numbers in a file, which is where `uptime` reads them:

```bash
cat /proc/loadavg
```

The first three fields are the averages. The fourth, such as `1/369`, is the number of runnable scheduling entities (processes and threads) right now and the total that exist, and the last is the most recently created process ID.

> [!NOTE]
> The load average belongs to the kernel, and the kernel is shared. Here it counts every process in Docker Desktop's virtual machine: yours, other containers' and Docker's own. Don't be surprised if it isn't zero when you're doing nothing.

### Watching the load climb

The best way to understand load is to make some. `yes` is a tiny program that prints `y` forever as fast as it can, which keeps one CPU fully busy. These parts make it safe to use:

- `> /dev/null` throws its output away. `/dev/null` is a special file that discards everything written to it.
- `timeout 300` in front stops it automatically after 300 seconds.
- `&` at the end runs it in the **background**, so you get your prompt back straight away. bash prints a job number and a process ID, such as `[1] 1234`.

```bash
timeout 300 yes > /dev/null &
timeout 300 yes > /dev/null &
uptime
```

Now run `uptime` every few seconds, using the Up arrow. The 1-minute average climbs towards 2, the number of busy processes (plus whatever else the virtual machine is doing), quickly at first and then more slowly. The 5-minute and 15-minute averages follow much more slowly. That's the moving average at work. To stop the processes early, run `pkill yes`, which stops every process called `yes` that you own.

::exercise[raise-the-load]

## Login sessions: who, w, users and last

When you log in to a Linux machine, at a text console, over the network with SSH or through a graphical login screen, a program checks your password and starts your shell. That stretch of time, from logging in to logging out, is a **login session**. The program that let you in, such as `login` or the SSH server, records it in two places:

- `/var/run/utmp` lists the sessions that are open **right now**. (`/var/run` is another name for `/run`.)
- `/var/log/wtmp` is the **history**: a record is added at every login and logout, and at every boot.

Four commands read those records:

| Command | Shows | Reads |
|---|---|---|
| `who` | One line per open session: user, terminal, login time and, for remote logins, where from | utmp |
| `users` | Just the names of the logged-in users, on one line | utmp |
| `w` | The `uptime` line, then one line per session with the terminal, where from, login time, idle time, CPU time used (`JCPU`, `PCPU`) and the command running (`WHAT`) | utmp and `/proc` |
| `last` | Past and current sessions, newest first, with how long each lasted, plus a `reboot` line for every boot | wtmp |

`who -b` is useful too: it prints the time of the last system boot.

```bash
who -b
```

### Why this container shows no sessions

Try the session commands:

```console verify=output
$ who
$ users
$ w -h
```

All three print nothing at all, and that's the honest answer. (`-h` tells `w` to leave out its header line. Without it you'd see just the `uptime` line and the column headings.) The terminal on the right isn't a login session: the app opens it by starting bash directly inside the container, with no login program, no password and no record. In fact the file of open sessions doesn't even exist here:

```console verify=output exit=2
$ ls /run/utmp
ls: cannot access '/run/utmp': No such file or directory
```

On a normal Ubuntu system, systemd creates `/run/utmp` during boot. This container never goes through a boot, so nobody creates it. `last` finds an empty history too:

```bash
last
```

It prints only a final line, `wtmp begins …`, with the date the history file starts.

On a real shared server, the same commands are full of information. `who` would list each person with a terminal such as `pts/0` (a *pseudo-terminal*, used by SSH and terminal windows) or `tty1` (a text console), and the address they connected from. `last` would show who logged in when, `still logged in` for open sessions, the duration of closed ones in hours and minutes, and the reboots in between. That's why administrators check `last` when they suspect someone logged in who shouldn't have.

> [!TIP]
> Don't confuse a **login session** with a **login shell**. Your terminal here runs bash as a login shell, which only means bash reads its login start-up files. Whether a *session* was recorded depends on how you got in, not on the shell.

## What you learned

- `uptime` shows the time, how long the kernel has been running, the number of sessions and three load averages. `-p` and `-s` give the duration and the boot time.
- The load average counts runnable processes and processes waiting for the disk, averaged over 1, 5 and 15 minutes. Compare it with the number of CPUs.
- A login session is recorded in utmp while it's open and in wtmp for history. `who`, `users` and `w` read utmp, and `last` reads wtmp.
- In this container no login program runs, so those commands honestly show no sessions.
