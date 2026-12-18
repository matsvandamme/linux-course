# Targets and dependencies

A booting system starts dozens of units, and many of them depend on each other: the web app needs its database, the database needs its file system, everything needs logging. systemd doesn't run a fixed script from top to bottom; it builds a graph of dependencies and starts as much as possible in parallel. In this lesson you'll learn the two kinds of edges in that graph, and the **targets** that tie it together.

## Two separate questions

When one unit relates to another, systemd asks two independent questions:

1. **Requirement**: if I start A, must B be started too? That's `Wants=` and `Requires=`.
2. **Ordering**: if both are being started, which goes first? That's `After=` and `Before=`.

These are separate axes, and mixing them up is the most common systemd mistake. `Requires=sd-db.service` alone starts the database *at the same time* as the app, and the app may well start first and fail to connect. `After=sd-db.service` alone only matters if something else starts the database; it never pulls it in. Usually you want both:

```text
[Unit]
Requires=sd-db.service
After=sd-db.service
```

The systemd manual says it plainly: ordering settings are "independent of and orthogonal to the requirement dependencies".

### Wants= or Requires=?

| Setting | Starting this unit… | If the other unit fails to start… | If the other unit is stopped later… |
|---|---|---|---|
| `Wants=` | also starts the other | this unit starts anyway | this unit keeps running |
| `Requires=` | also starts the other | this unit isn't started (when also ordered `After=`) | this unit is stopped too |

`Wants=` is the robust default; a missing optional helper doesn't take your service down. Use `Requires=` when the unit genuinely can't work without the other. (`BindsTo=` is stronger still: the unit stops whenever the other one does, even by itself.) `Before=` is simply `After=` seen from the other side.

### Default dependencies

You rarely see the full picture in a unit file, because systemd adds **default dependencies** to most units. This lesson's setup created a bare `sd-app.service` with no dependencies at all, yet:

```console verify=output
$ systemctl show -p Requires --value sd-app | tr ' ' '\n' | sort
sysinit.target
system.slice
$ systemctl show -p After --value sd-app | tr ' ' '\n' | sort
basic.target
sysinit.target
system.slice
systemd-journald.socket
```

Every ordinary service is ordered after `basic.target` (the basic system is up) and requires `sysinit.target` (early boot is done), so your units never start before the system can run them. `tr` turns the space-separated list into lines, and `sort` puts them in a stable order.

::exercise[require-and-order]

## Targets: synchronisation points

A **target** is a unit that does nothing by itself. It has no process; it exists to be depended on. Look at the one a normal server boots into, without its licence comments:

```console verify=output
$ systemctl cat multi-user.target | grep -v '^#'
[Unit]
Description=Multi-User System
Documentation=man:systemd.special(7)
Requires=basic.target
Conflicts=rescue.service rescue.target
After=basic.target rescue.service rescue.target
AllowIsolate=yes
```

That's all. The real content of `multi-user.target` comes from the other direction: every enabled service with `WantedBy=multi-user.target` has a symlink in `/etc/systemd/system/multi-user.target.wants/`, and starting the target starts them all. Reaching a target means "everything it wants has been dealt with", so other units can order themselves `After=` it. That's why targets are called **synchronisation points**: `network-online.target`, `time-sync.target` and `timers.target` all say "from here on, this is available".

You can create your own target to group units. A target that `Wants=` several services starts them all with one command, and stopping it is up to you:

```text
[Unit]
Description=My application stack
Wants=first.service second.service
```

To see a unit's dependency tree, use `list-dependencies`; `--reverse` shows who depends on it, and `--after` follows ordering instead of requirement:

```bash
systemctl list-dependencies sd-app.service
systemctl list-dependencies --reverse sd-db.service
```

::exercise[group-target]

## The default target and runlevels

At boot, systemd starts `default.target`. On Ubuntu that's a symlink to `graphical.target`, even in this lab, which has no display:

```console verify=output
$ systemctl get-default
graphical.target
$ readlink /usr/lib/systemd/system/default.target
graphical.target
```

`graphical.target` pulls in `multi-user.target` and adds a display manager if one is installed; on a server without one, the two end up the same. Older Linux systems (SysV init) used numbered **runlevels** instead of targets, and systemd still ships compatibility aliases for them:

```console verify=output
$ for n in 0 1 2 3 4 5 6; do echo "runlevel$n.target -> $(readlink /usr/lib/systemd/system/runlevel$n.target)"; done
runlevel0.target -> poweroff.target
runlevel1.target -> rescue.target
runlevel2.target -> multi-user.target
runlevel3.target -> multi-user.target
runlevel4.target -> multi-user.target
runlevel5.target -> graphical.target
runlevel6.target -> reboot.target
```

| Command | What it does |
|---|---|
| `systemctl get-default` | shows the boot target |
| `sudo systemctl set-default multi-user.target` | links `/etc/systemd/system/default.target` to it; takes effect at the next boot |
| `sudo systemctl isolate multi-user.target` | switches *now*: starts that target and stops everything it doesn't need (like the old `telinit 3`) |
| `sudo systemctl rescue` | single-user rescue mode, for repairs |

> [!WARNING]
> `isolate` stops every unit that the new target doesn't need. On a real machine, `isolate rescue.target` stops the network and logs out remote users; here it would stop cron, logging and everything you've set up. If you try it, use Reset Lesson to get the lab back.

::exercise[default-target]

## How long did boot take?

`systemd-analyze` reports on the boot itself:

```bash
systemd-analyze
systemd-analyze critical-chain
systemd-analyze blame
```

The first prints the total start-up time (in a container there's no firmware or kernel phase, only *userspace*). `critical-chain` shows the chain of ordering dependencies that determined when the default target was reached, with each unit's start time after `@` and its duration after `+`. `blame` lists units by how long they took to start. A slow unit only delays boot if it's on the critical chain, which is exactly what ordering dependencies decide.

## What you learned

- Requirement (`Wants=`, `Requires=`) and ordering (`After=`, `Before=`) are separate; usually you need one of each.
- `Wants=` is the robust choice; `Requires=` also stops this unit when the other is stopped.
- Targets are units without processes that group others and act as synchronisation points; `.wants/` symlinks fill them.
- `default.target` decides what boots; `set-default` changes it, `isolate` switches now, and the runlevel targets map the old numbers.
- `systemctl list-dependencies` and `systemd-analyze critical-chain` show the graph systemd built.
