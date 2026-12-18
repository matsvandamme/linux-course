# Managing services

Installing a package puts a service on the system; it doesn't decide whether that service runs now, or at the next boot, or never. Those are three separate decisions, and `systemctl` has a verb for each. In this lesson you'll use them on real daemons: nginx, dnsmasq and postfix, which this lab has installed but left switched off.

## Two switches: active and enabled

Every service has two independent states, and confusing them is the most common mistake with systemd:

- **active** means it's running *now*. `start` and `stop` change it, and it's lost at shutdown.
- **enabled** means it will be started *at boot*. `enable` and `disable` change it, and it's stored on disk.

This lesson's setup started nginx but didn't enable it, so right now it's one without the other:

```console verify=output exit=1
$ systemctl is-active nginx
active
$ systemctl is-enabled nginx
disabled
```

After a reboot nginx would stay off. The reverse happens too: a service can be enabled but stopped, because someone stopped it by hand after boot.

## Starting, stopping and restarting

Changing a service's state needs root, so these all start with `sudo`:

```bash
sudo systemctl start dnsmasq
sudo systemctl stop dnsmasq
sudo systemctl restart dnsmasq
systemctl status dnsmasq
```

`start` and `stop` print nothing when they succeed, so follow them with `status` or `is-active`. `restart` stops the service and starts it again: new processes, new PIDs, and a brief moment when the service isn't there. `try-restart` restarts only a service that's already running.

> [!NOTE]
> For a service with `Type=simple` (the default), `systemctl start` reports success as soon as systemd has forked the process, before the program has even run. A program that crashes immediately still looks like a successful start. Always check `status` afterwards; you'll learn about the `Type=` setting in *Writing a service*.

## Reload versus restart

Many daemons can re-read their configuration without stopping: they keep their main process and their open connections, and just apply the new settings. That's a **reload**. A unit can be reloaded only if its unit file says how, in an `ExecReload=` line:

```console verify=output exit=3
$ systemctl show -p CanReload --value nginx
yes
$ systemctl show -p CanReload --value cron
no
$ sudo systemctl reload cron
Failed to reload cron.service: Job type reload is not applicable for unit cron.service.
```

`systemctl show` prints a unit's properties, `-p` picks one and `--value` drops the `Name=` prefix. nginx's `ExecReload=` runs `nginx -s reload`, which tells the running master process to re-read its files, start new workers and let the old ones finish their requests. cron has no reload, so for cron you restart. When you don't know, `sudo systemctl reload-or-restart <unit>` reloads if it can and restarts otherwise.

Two habits make config changes safe:

1. **Test the configuration first** if the program can: `sudo nginx -t` checks nginx's files and says `syntax is ok` or points at the broken line. A reload with a broken file leaves the old configuration running; a restart with a broken file leaves you with no web server.
2. **Reload, then check** that the change took effect.

> [!WARNING]
> `systemctl reload` re-reads the *program's* configuration (`/etc/nginx/...`). It doesn't re-read the *unit file*. After editing a unit file you need `sudo systemctl daemon-reload`, which you'll practise in *Writing a service*.

::exercise[reload-nginx]

## Enabling: symlinks in .wants

What does `enable` actually do? Watch it:

```console verify=output
$ sudo systemctl enable nginx
Synchronizing state of nginx.service with SysV service script with /usr/lib/systemd/systemd-sysv-install.
Executing: /usr/lib/systemd/systemd-sysv-install enable nginx
Created symlink /etc/systemd/system/multi-user.target.wants/nginx.service → /usr/lib/systemd/system/nginx.service.
$ readlink /etc/systemd/system/multi-user.target.wants/nginx.service
/usr/lib/systemd/system/nginx.service
$ sudo systemctl disable nginx
Synchronizing state of nginx.service with SysV service script with /usr/lib/systemd/systemd-sysv-install.
Executing: /usr/lib/systemd/systemd-sysv-install disable nginx
Removed "/etc/systemd/system/multi-user.target.wants/nginx.service".
```

Enabling is nothing more than a **symlink**. nginx's unit file has `WantedBy=multi-user.target` in its `[Install]` section, so `enable` creates a link in the directory `multi-user.target.wants/`. At boot, when systemd starts `multi-user.target`, it starts everything that target *wants*, including nginx. `disable` removes the link. The two *Synchronizing* lines appear because nginx also ships an old-style `/etc/init.d/nginx` script, and Ubuntu keeps that script's boot links in step.

Neither `enable` nor `disable` touches the running service. To do both at once, add `--now`: `enable --now` enables and starts, and `disable --now` disables and stops.

> [!NOTE]
> You may notice port 22 listening although `systemctl is-enabled ssh` says `disabled`. On Ubuntu 24.04 SSH uses **socket activation**: `ssh.socket` is enabled and listens on port 22, and systemd starts `ssh.service` only when the first connection arrives. To switch SSH off completely you'd stop and disable `ssh.socket` too.

::exercise[enable-dnsmasq]

## Masking: a symlink to /dev/null

A disabled service can still be started: by hand, or by another unit that wants it. When a service must **never** run, for example because it conflicts with another, **mask** it:

```console verify=output exit=1
$ sudo systemctl mask ssh
Created symlink /etc/systemd/system/ssh.service → /dev/null.
Masking 'ssh.service', but its triggering units are still active:
ssh.socket
$ readlink /etc/systemd/system/ssh.service
/dev/null
$ sudo systemctl start ssh
Failed to start ssh.service: Unit ssh.service is masked.
```

Masking creates a unit file in `/etc/systemd/system` that points to `/dev/null`. Because `/etc` takes precedence over `/usr/lib`, systemd finds the empty "file" first and refuses every attempt to start it. Notice the warning, too: systemd noticed that `ssh.socket` could still try to start the masked service. `unmask` removes the link again:

```console verify=output
$ sudo systemctl unmask ssh
Removed "/etc/systemd/system/ssh.service".
```

Like `enable`, `mask` doesn't stop a running service unless you add `--now`.

::exercise[mask-postfix]

## The verbs at a glance

| Command | Now | At boot | Stored |
|---|---|---|---|
| `start` / `stop` | runs / stops | unchanged | no |
| `restart` | stops and starts again | unchanged | no |
| `reload` | re-reads the program's config | unchanged | no |
| `enable` / `disable` | unchanged (unless `--now`) | starts / doesn't start | symlink in `*.wants/` |
| `mask` / `unmask` | unchanged (unless `--now`) | can't start at all | symlink to `/dev/null` |

## What you learned

- *Active* (running now) and *enabled* (started at boot) are separate; `enable --now` sets both.
- `reload` keeps the main process and applies new configuration; `restart` replaces the processes. Test the configuration first, for example with `nginx -t`.
- `enable` creates a symlink in a target's `.wants/` directory, as listed in the unit's `[Install]` section.
- `mask` links the unit to `/dev/null` in `/etc/systemd/system`, so nothing can start it; `unmask` undoes it.
- Socket activation can start a disabled service: check the `.socket` unit too.
