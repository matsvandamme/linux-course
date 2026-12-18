# Priorities and resource limits

When several processes want the CPU at once, the kernel has to choose. **Niceness** is how you tell it which ones matter less. And to stop one process from exhausting the whole machine, every process carries **resource limits**: how many files it may open, how big its core dumps may be, and more. This lesson covers both, and what this container won't let even root do.

## Niceness

Linux's scheduler shares CPU time between the processes that are ready to run. Each process has a **nice value** from -20 to 19, and the default is 0. The higher the value, the *nicer* the process is to others: it gets a smaller share of the CPU when there's competition. Lower values mean a bigger share. A nice value only matters when processes compete; on an idle machine, a process at nice 19 still gets all the CPU it wants.

You can see nice values in several places:

- the `NI` column of `top`, where `PR` is 20 plus `NI` for normal processes;
- `ps -o pid,ni,comm`, and `ps -l`;
- the `STAT` column of `ps aux`: `N` means nice above 0, `<` means below 0.

Children inherit their parent's nice value.

## Starting a process with nice

`nice` runs a command with an adjusted nice value. On its own it prints the current value, which makes it handy for experiments:

```console verify=output
$ nice
0
$ nice -n 10 nice
10
$ nice -n 25 nice
19
```

`-n 10` adds 10 to the current value. Without `-n`, `nice` adds 10 too. Values beyond the range are clamped, so 25 becomes 19. A typical use is a long, unimportant job such as a backup or a big compile:

```bash
nice -n 15 tar czf /tmp/backup.tar.gz ~/lessons
```

## Changing a running process: renice

`renice` changes the nice value of processes that are already running. With `-p` it takes PIDs (the default), with `-g` process groups and with `-u` all processes of a user. Careful with `-u`: `renice -n 5 -u learner` would make every process you own nicer, your terminal shell included, and you couldn't undo it.

```bash
renice -n 10 -p 1234
renice -n 5 -g 1234
```

In the Ubuntu 24.04 version, `-n` sets the value absolutely, so `renice -n 10` means "set to 10", and it reports the change as `1234 (process ID) old priority 0, new priority 10`.

As an ordinary user you can only make your own processes *nicer*. You can't lower a nice value, not even back to where it was: once you've reniced a process from 0 to 10, it stays at 10 or above. A lower value means taking CPU from everybody else, which is a privilege. (A resource limit called `RLIMIT_NICE` can grant users a little of that privilege; here it's 0, which `ulimit -e` shows.) Trying anyway fails with `Permission denied`.

::exercise[nice-the-report]

## Raising priority needs CAP_SYS_NICE, which this container lacks

On a normal Linux machine, root may set any nice value, including negative ones. The kernel doesn't actually check "is this root?", though: it checks for the **capability** `CAP_SYS_NICE`, one of the slices into which root's power is divided. Docker removes that capability from containers by default, so here nobody can raise a priority, not even root:

```console verify=output
$ nice -n -5 nice
nice: cannot set niceness: Permission denied
0
$ sudo nice -n -5 nice
nice: cannot set niceness: Permission denied
0
```

`nice` warns and then runs the command anyway, at the unchanged value 0. The capability isn't even in the container's *bounding set*, the upper limit on what any process here can ever obtain:

```console verify=output exit=1
$ sudo capsh --has-b=cap_sys_nice
cap[cap_sys_nice] not in bounding vector
```

The same goes for `renice`: lowering the value of your own process fails with `Permission denied`, and `sudo renice` on someone else's process fails with `Operation not permitted`, because without `CAP_SYS_NICE` root may only renice processes that belong to root. `htop`'s **F7** key hits the same wall.

> [!LIMITATION]
> Negative nice values can't be demonstrated in this environment. On your own Linux machine, `sudo nice -n -5 command` and `sudo renice -n -5 -p <pid>` work, because root there has `CAP_SYS_NICE`. The Expert level returns to capabilities and to the scheduler in detail.

## Resource limits

Every process carries a set of **resource limits** (*rlimits*), each with two values:

- the **soft limit**, which the kernel actually enforces;
- the **hard limit**, the ceiling for the soft one.

A process may move its soft limit anywhere up to the hard limit, and may lower its hard limit, but lowering a hard limit can't be undone without the capability `CAP_SYS_RESOURCE`. Limits are inherited by child processes and kept across running a new program, so limits set in a shell apply to everything started from it.

bash's `ulimit` builtin shows and sets the shell's own limits. `ulimit -a` lists them all; `-S` and `-H` pick the soft or hard value:

| Option | Limit |
|---|---|
| `-n` | Open files (file descriptors) |
| `-u` | Processes for this user |
| `-c` | Core dump size (0 means no core dumps) |
| `-s` | Stack size |
| `-v` | Virtual memory |
| `-t` | CPU time, in seconds |
| `-f` | Size of files the process writes |

```console verify=output
$ ulimit -Sc; ulimit -Hc
0
unlimited
```

So core dumps are off by default (soft limit 0), but you're allowed to switch them on, up to unlimited.

Setting a value with neither `-S` nor `-H` sets **both** limits, which is a common way to lock yourself in. Try it in a child shell, so your own shell isn't affected:

```console verify=output exit=1
$ bash -c 'ulimit -n 4096; ulimit -n; ulimit -n 8192'
4096
bash: line 1: ulimit: open files: cannot modify limit: Operation not permitted
```

After `ulimit -n 4096`, the hard limit is 4096 too, and an ordinary process can't raise it again. Use `ulimit -S -n 4096` to change only the soft limit. In this container root can't raise a hard limit either, because `CAP_SYS_RESOURCE` is also missing:

```console verify=output exit=1
$ sudo bash -c 'ulimit -n 4096; ulimit -n 8192'
bash: line 1: ulimit: open files: cannot modify limit: Operation not permitted
```

## prlimit: limits of any process

`ulimit` only works on the shell itself. `prlimit`, from util-linux, reads and changes the limits of another running process, or starts a command with given limits. Limits are written `soft:hard`, and either side may be left out:

```console verify=output
$ prlimit --nofile=256:4096 bash -c 'ulimit -Sn; ulimit -Hn'
256
4096
```

```bash
prlimit --pid 1234
prlimit --pid 1234 --nofile
prlimit --pid 1234 --nofile=4096:
```

The first shows every limit of process 1234, the second only open files, and the third raises the soft open-files limit to 4096 and leaves the hard one alone. You can also read any process's limits from `/proc/<pid>/limits`.

You may change the limits of processes that are entirely yours (same user and group IDs); for anybody else's you need `CAP_SYS_RESOURCE`. So, in this container, even `sudo prlimit --pid` on one of your processes fails with `Operation not permitted`.

::exercise[raise-the-soft-limit]

## limits.conf: limits for every login

Setting limits by hand doesn't scale. To give a user or group the same limits at every login, add lines to `/etc/security/limits.conf`, or better, to a file of your own in `/etc/security/limits.d/` ending in `.conf`. Each line has four fields:

```text
# <domain>  <type>  <item>   <value>
learner     soft    nofile   4096
@students   hard    nproc    200
*           soft    core     0
```

- **domain** is a user name, `@group`, or `*` for everyone (group and `*` entries don't apply to root);
- **type** is `soft`, `hard`, or `-` for both;
- **item** is the limit: `nofile`, `nproc`, `core`, `cpu`, `as`, `nice`, `maxlogins` and more (see `man limits.conf`);
- **value** is the number, or `unlimited`.

These files are read by **`pam_limits`**, a PAM module (PAM is the system that handles logins). It applies the limits when a *login session* starts: on Ubuntu that's console logins, SSH, `su`, `sudo`, `runuser` and cron, as configured in `/etc/pam.d/`. The settings exist only for that session and its children. Nothing changes for processes that are already running, and the file is not a live, system-wide setting.

> [!LIMITATION]
> Your terminal in this app isn't a login: it's started by `docker exec`, which doesn't use PAM, so `limits.conf` never applies to it, even after you open a new terminal. To see the effect, start a real login session for yourself inside the container, for example with `sudo -u learner -i bash -c 'ulimit -Sn; ulimit -Hn'` or `su - learner` (the password is `learner`). Also, a hard limit above the current one can't take effect here: root lacks `CAP_SYS_RESOURCE`, and for open files the kernel's own ceiling, `/proc/sys/fs/nr_open`, is 1048576 anyway.

::exercise[limits-for-logins]

## What you learned

- Nice values run from -20 (greedy) to 19 (nice). `nice` starts a command with one, `renice` changes a running process.
- Ordinary users can only make their processes nicer; raising priority needs `CAP_SYS_NICE`, which no one has in this container.
- Every process has soft and hard resource limits; `ulimit` changes the shell's own, `prlimit` any process's, and `/proc/<pid>/limits` shows them.
- A hard limit can be lowered but not raised again without `CAP_SYS_RESOURCE`.
- `limits.conf` and `limits.d` set limits for login sessions through `pam_limits`, and only at login.
