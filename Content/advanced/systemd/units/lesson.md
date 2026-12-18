# Init and units

When the kernel has finished booting, it starts exactly one program, and everything else in user space descends from it. On Ubuntu that program is **systemd**. In this lesson you'll meet it, learn the vocabulary it uses (units, unit types, states) and practise the two questions an administrator asks most: *what is running?* and *what went wrong?*

## PID 1

Every process has a process ID, and the first process the kernel starts gets PID 1. Look at it:

```console verify=output
$ ps -o pid,comm -p 1
    PID COMMAND
      1 systemd
```

PID 1 is special, and it has three jobs:

1. **Starting** the system: mounting file systems, starting services in the right order, bringing up login prompts.
2. **Supervising** what it started: noticing when a service dies, logging why, restarting it if told to, and stopping everything cleanly at shutdown.
3. **Reaping orphans.** When a process exits, its parent must collect its exit status with `wait()`. If the parent dies first, the kernel hands the orphaned child to PID 1 (or to a *subreaper*), which then collects it so that no finished process lingers as a zombie.

You can watch the third job happen. The parentheses below start a subshell, the subshell starts `sleep` in the background and exits at once, leaving `sleep` without a parent:

```console verify=output
$ (sleep 60 >/dev/null 2>&1 &)
$ ps -o ppid=,comm= -p "$(pgrep -n -x sleep)"
      1 sleep
```

`ps -o ppid=` prints the parent's PID, and `pgrep -n -x sleep` finds the newest process named exactly `sleep`. Its parent is now 1.

> [!NOTE]
> This lab is a container, and systemd knows it. `systemd-detect-virt` prints `docker`, and `hostnamectl` reports the chassis as `container`. In the course's ordinary labs PID 1 is `tini`, a tiny init that only reaps; this lab runs the real systemd so that you can manage services. Docker stops the container by sending systemd `SIGRTMIN+3`, which systemd's manual documents as "halt the machine".

```console verify=output
$ systemd-detect-virt
docker
```

## Units and unit types

systemd manages **units**. A unit is anything systemd can start, stop or watch, and its name ends in its type:

```console verify=output
$ systemctl -t help
Available unit types:
service
mount
swap
socket
target
device
automount
timer
path
slice
scope
```

The ones you'll use most:

| Type | What it represents | Example |
|---|---|---|
| `.service` | a program and its processes | `cron.service` |
| `.socket` | a listening socket that starts a service on demand | `ssh.socket` |
| `.target` | a group of units, used as a synchronisation point | `multi-user.target` |
| `.timer` | a schedule that starts another unit | `logrotate.timer` |
| `.mount` | a mounted file system | `tmp.mount` |
| `.slice`, `.scope` | groups of processes for resource control | `system.slice`, `init.scope` |

Devices, mounts and scopes are mostly created by systemd itself. Services, sockets, timers and targets are usually described by **unit files**.

## Unit files and where they live

`systemctl cat` prints a unit's file, with its path in a comment on the first line:

```console verify=output
$ systemctl cat cron
# /usr/lib/systemd/system/cron.service
[Unit]
Description=Regular background program processing daemon
Documentation=man:cron(8)
After=remote-fs.target nss-user-lookup.target

[Service]
EnvironmentFile=-/etc/default/cron
ExecStart=/usr/sbin/cron -f -P $EXTRA_OPTS
IgnoreSIGPIPE=false
KillMode=process
Restart=on-failure
SyslogFacility=cron

[Install]
WantedBy=multi-user.target
```

It's an INI-style file: `[Unit]` describes the unit and its relations to others, `[Service]` says how to run the program, and `[Install]` says what `systemctl enable` should do. You'll write your own later in this module.

systemd looks for unit files in a list of directories, and the **first match wins**:

```bash
systemd-analyze unit-paths
```

Three of them matter day to day:

| Directory | Who writes there | Precedence |
|---|---|---|
| `/etc/systemd/system` | you, the administrator | highest |
| `/run/systemd/system` | runtime, lost at reboot | middle |
| `/usr/lib/systemd/system` | packages (`apt`) | lowest |

So a package ships `/usr/lib/systemd/system/cron.service`, and if you put a file with the same name in `/etc/systemd/system`, yours replaces it completely. A package upgrade never touches `/etc/systemd/system`, which is why your changes belong there. (On Ubuntu `/lib` is a symlink to `/usr/lib`, so you'll see both spellings.) To change only a few settings instead of replacing the whole file, you use a **drop-in**, which you'll meet in *Writing a service*.

## Listing units and their states

`systemctl list-units` shows the units systemd has loaded and that are active, and `--type` narrows the list:

```bash
systemctl list-units --type=service
```

Each line has three state columns:

- **LOAD**: did systemd find and parse the unit file (`loaded`, `not-found`, `masked`)?
- **ACTIVE**: the general state, one of `active`, `inactive`, `activating`, `deactivating` or `failed`.
- **SUB**: the type-specific detail, such as `running` or `exited` for a service, or `listening` for a socket.

`systemctl list-units --all` includes inactive units, and `systemctl list-unit-files` lists every unit file installed, loaded or not.

For a quick yes or no, scripts use `is-active` and `is-enabled`. They print a word and set their exit status:

```console verify=output
$ systemctl is-active cron
active
$ systemctl is-enabled cron
enabled
```

## systemctl status

`systemctl status` is the command you'll type most:

```bash
systemctl status cron
```

The output changes every time (PIDs, uptimes), so here's what to read in it:

- **Loaded:** the unit file's path, whether it's enabled, and the *preset* (what the distribution would choose).
- **Active:** the state and since when, for example `active (running) since …`.
- **Main PID:** the main process, and for a failed service its exit code or signal, such as `(code=exited, status=1/FAILURE)`.
- **CGroup:** every process that belongs to the unit, as a tree.
- The last few **log lines** from the journal. As `learner` you may see *some journal files were not opened due to insufficient permissions*; run `sudo systemctl status cron` to see all of them.

The CGroup line is the key to how systemd supervises. Each service runs in its own **control group** (cgroup), a kernel container for processes. Anything a service starts, even a process that forks twice to hide, stays in the service's cgroup, so systemd always knows which processes belong to which unit. That works backwards too: give `systemctl status` a **PID** and it tells you which unit the process belongs to. `ps` can show it as a column:

```console verify=output
$ ps -o unit= -p 1
init.scope
$ ps -o unit= -p $$
init.scope
```

PID 1 lives in `init.scope`. So does your shell (`$$` is the shell's own PID), because the course starts terminals with `docker exec`, which places them beside PID 1 rather than in a login session.

::exercise[whose-process]

## When a unit fails

A service enters the `failed` state when its process exits with a non-zero status, is killed by a signal, or times out. systemd records why, and a single failed unit makes the whole system report itself as **degraded**:

```console verify=output exit=1
$ systemctl is-system-running
degraded
```

On a healthy system that says `running`. This lab says `degraded` right now because the lesson's setup planted a broken service for you to find. These commands find it and explain it:

```bash
systemctl --failed
systemctl status <unit>
```

In `status`, look at the `Main PID:` or `Process:` line: `status=3` means the program called `exit(3)`, and the log lines below usually say why. `systemctl reset-failed` clears the recorded failure once you've dealt with it, but it doesn't fix anything.

> [!TIP]
> A common mistake is to read only the `Active:` line. `failed (Result: exit-code)` tells you *that* the program gave up; the exit status and the log lines tell you *why*.

::exercise[failed-unit]

## What you learned

- systemd is PID 1: it starts the system, supervises services and reaps orphaned processes.
- Units have types (`.service`, `.socket`, `.target`, `.timer`, …) and unit files live in `/usr/lib/systemd/system` (packages) and `/etc/systemd/system` (you, higher precedence).
- `systemctl list-units`, `is-active`, `is-enabled` and `status` show what's loaded and in which state; LOAD, ACTIVE and SUB are separate columns.
- Every process belongs to one unit's cgroup, so `systemctl status <PID>` or `ps -o unit=` tells you who started it.
- `systemctl --failed` and the exit status in `systemctl status` explain a degraded system.
