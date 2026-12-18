# Writing a service

Sooner or later you'll have a program of your own that should run in the background: start at boot, run as an ordinary user, and come back if it crashes. Instead of a fragile `nohup … &` in a startup script, you describe it in a **unit file** and let systemd do the supervising. In this lesson you'll write one, debug a broken one, and change a packaged one without touching its file.

## Anatomy of a service unit

Here's the smallest useful unit, which the lesson's setup left in your lesson folder:

```console verify=output
$ cat ~/lessons/writing-units/sd-hello.service
[Unit]
Description=A first unit

[Service]
ExecStart=/usr/bin/sleep infinity
```

- `[Unit]` holds generic settings: a `Description=` for `systemctl status`, and later the dependencies.
- `[Service]` says what to run. `ExecStart=` is the command: an absolute path (or a plain program name, which systemd looks up in a fixed list of directories, not your `$PATH`) followed by its arguments. It isn't run by a shell, so pipes, `>` and `&&` don't work there; use `/bin/sh -c '…'` if you need them. A literal `$` must be written `$$`, because systemd expands `$VAR` itself.
- `[Install]`, missing here, tells `systemctl enable` where to hook the unit in. Without it, `systemctl is-enabled` reports `static`: the unit can be started, but not enabled.

## Installing it: daemon-reload

Your own units go in `/etc/systemd/system`. systemd doesn't watch that directory; after adding or changing a unit file you tell it to re-read its configuration with `daemon-reload`:

```console verify=output
$ sudo cp ~/lessons/writing-units/sd-hello.service /etc/systemd/system/
$ sudo systemctl daemon-reload
$ sudo systemctl start sd-hello
$ systemctl is-active sd-hello
active
$ sudo sed -i 's/^Description=.*/Description=My first unit/' /etc/systemd/system/sd-hello.service
$ systemctl show -p NeedDaemonReload --value sd-hello
yes
$ systemctl show -p Description --value sd-hello
A first unit
$ sudo systemctl daemon-reload
$ systemctl show -p Description --value sd-hello
My first unit
```

After the edit, systemd still used the old description, and its `NeedDaemonReload` property said so. Only `daemon-reload` made the change visible. `systemctl start` and `status` print a warning in that situation (*The unit file … changed on disk*); when you see it, run `daemon-reload`.

> [!NOTE]
> `daemon-reload` changes systemd's idea of the unit, not the running process. A new `ExecStart=`, `User=` or `Environment=` only takes effect the next time the service starts, so follow it with `sudo systemctl restart <unit>`.

## Type=: when is a service "started"?

systemd needs to know when a service has finished starting, so that it can start whatever waits for it. `Type=` describes the program's start-up behaviour:

| Type | systemd considers it started… | Typical use |
|---|---|---|
| `simple` (the default) | as soon as it has forked the process | programs that stay in the foreground |
| `exec` | once the program has actually been executed | the same, but a missing binary or user makes `start` fail |
| `forking` | when the started process exits, leaving a child behind | classic daemons that put themselves in the background, such as nginx |
| `oneshot` | when the process has exited | scripts that do a job and finish |
| `notify` | when the program sends "READY=1" to systemd | daemons written for systemd, such as rsyslog and ssh |

You can see the types of the services on this system:

```console verify=output
$ for u in cron nginx rsyslog postfix; do echo "$u: $(systemctl show -p Type --value $u)"; done
cron: simple
nginx: forking
rsyslog: notify
postfix: oneshot
```

`postfix.service` on Ubuntu is a `oneshot` wrapper that runs `/bin/true` with `RemainAfterExit=yes`, so it shows *active (exited)*: done, but counted as active. For your own long-running programs, `Type=exec` is the safe choice: the program must stay in the foreground, and errors such as a misspelt path are reported by `systemctl start` itself.

## Running as a user, in a directory, with an environment

Services run as root unless you say otherwise. Three settings from the `[Service]` section shape the process's world:

- `User=learner` (and optionally `Group=`) runs the program as that account. Use it for everything that doesn't truly need root.
- `WorkingDirectory=/some/dir` sets the current directory, which matters for programs that use relative paths. Without it, a system service starts in `/`.
- `Environment=NAME=value` sets an environment variable; `EnvironmentFile=/etc/default/name` reads them from a file. A service doesn't inherit your shell's variables.

## Restart=: bringing it back

`Restart=` decides what systemd does when the main process ends without being asked to:

| Restart= | Restarts after… |
|---|---|
| `no` (the default) | nothing |
| `on-failure` | a non-zero exit status, a crash by signal, or a timeout |
| `on-abnormal` | a crash by signal or a timeout, not a plain non-zero exit |
| `always` | any exit, even a clean one |

`on-failure` is the usual choice. `RestartSec=` sets the pause before restarting (100 ms by default), and if a service fails too often in a short time (by default 5 starts in 10 seconds), systemd gives up and leaves it `failed` (with the result `start-limit-hit`) so that it doesn't loop forever; once you've fixed the cause, `sudo systemctl reset-failed <unit>` lets you start it again. A `systemctl stop` never triggers a restart.

Putting it together, a typical service for a script looks like this:

```text
[Unit]
Description=Something useful

[Service]
Type=exec
User=learner
WorkingDirectory=/home/learner/app
ExecStart=/home/learner/app/run.sh
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

`WantedBy=multi-user.target` means "when enabled, start me as part of the normal multi-user boot", the same line you saw in nginx's and cron's units.

::exercise[heartbeat-service]

## Checking a unit: systemd-analyze verify

When systemd meets a setting it doesn't understand, it logs a warning, **ignores the line** and carries on. A typo can therefore silently drop a setting. `systemd-analyze verify` loads a unit file and reports every such problem, without starting anything. The lesson's setup installed a broken unit:

```console verify=output exit=1
$ systemd-analyze verify /etc/systemd/system/sd-clock.service
/etc/systemd/system/sd-clock.service:5: Failed to parse service type, ignoring: simpel
/etc/systemd/system/sd-clock.service:7: Failed to parse service restart specifier, ignoring: sometimes
sd-clock.service: Command /usr/bin/slep is not executable: No such file or directory
```

Each line names the file, the line number and what went wrong. A clean unit produces no output at all and exit status 0. Make `verify` a habit before every `daemon-reload`.

::exercise[fix-broken-unit]

## Changing a packaged unit: drop-ins

Suppose a package ships a unit in `/usr/lib/systemd/system` and you want to change one setting. Editing that file is a mistake: the next package upgrade overwrites it. Copying the whole file to `/etc/systemd/system` works, but then you miss every improvement the package makes later.

The right tool is a **drop-in**: a small `.conf` file in a directory named after the unit plus `.d`, containing only the lines you want to add or change. systemd reads the unit file first, then the drop-ins on top of it. This lesson's setup installed a "packaged" greeter:

```console verify=output
$ systemctl cat sd-greeter
# /usr/lib/systemd/system/sd-greeter.service
[Unit]
Description=Linux Course greeter

[Service]
Environment=GREETING=Hello
ExecStart=/bin/sh -c 'while :; do echo "$$GREETING from the greeter"; sleep 30; done'
```

`sudo systemctl edit sd-greeter` creates the drop-in for you: it opens an editor (nano, in this lab) on a new `/etc/systemd/system/sd-greeter.service.d/override.conf`, and runs `daemon-reload` when you save. You can also create the directory and file yourself; then run `daemon-reload` by hand. A drop-in needs its section header:

```text
[Service]
Environment=GREETING=Bonjour
```

Afterwards, `systemctl cat` shows the unit file followed by each drop-in, each with its path, so you can always see where a setting comes from. `systemd-delta` lists every overridden or extended unit on the system.

> [!WARNING]
> Settings that can appear several times, such as `ExecStart=`, are *added to* by a drop-in, not replaced. To replace the command, first clear the list with an empty assignment: `ExecStart=` on one line, then `ExecStart=/new/command` on the next.

::exercise[drop-in-override]

## What you learned

- A service unit has `[Unit]`, `[Service]` and `[Install]` sections; `ExecStart=` isn't run by a shell.
- Your units go in `/etc/systemd/system`; after every change run `daemon-reload`, and restart the service to apply it.
- `Type=` says when a service counts as started; `Restart=on-failure` brings a crashed service back.
- `User=`, `WorkingDirectory=` and `Environment=` set who, where and with which variables the program runs.
- `systemd-analyze verify` finds the typos systemd would otherwise ignore, and drop-ins in `<unit>.d/*.conf` change packaged units safely.
