# udev and device naming

Plug two USB disks into a Linux machine and the kernel names them `sda` and `sdb`, in whatever order they happened to answer. Reboot, and the order may swap. Something has to give devices names you can rely on, set their permissions and react when they come and go. On almost every Linux system that something is **udev**. In this lesson you'll learn how it works, write its rules and test them.

## From kernel event to /dev entry

When the kernel finds a device, at boot or on hot-plug, three things happen:

1. The kernel registers the device in sysfs and, on a normal system, creates its node in `/dev` itself (in a filesystem called *devtmpfs*), with a default name such as `sda` or `ttyUSB0`.
2. It broadcasts a **uevent**: a small message with the action (`add`, `remove`, `change`, …), the device's path in `/sys` and the properties from its `uevent` file.
3. The udev daemon, `systemd-udevd`, receives the event, runs it through its **rules**, and acts on the result: it sets the node's owner, group and mode, creates extra **symlinks**, stores properties in its database, renames network interfaces and starts programs.

Devices present before udev started never sent it an event, so at boot `udevadm trigger` asks the kernel to replay events for everything already there. This is called *coldplugging*.

> [!LIMITATION]
> No udev daemon runs in this container, `/sys` is mounted read-only, and Docker gives the container its own small `/dev` (there's no `/dev/disk` here). So you can't watch real events or see udev's links. What you *can* do is write rules, check them with `udevadm verify`, and let `udevadm test` simulate exactly what udev would do with a device, which is how administrators debug rules on real systems too.

## Rules files

udev reads rules from four directories:

| Directory | Who puts files there |
|---|---|
| `/usr/lib/udev/rules.d` | Packages (on Ubuntu, `/lib` is a link to `/usr/lib`). Don't edit these. |
| `/usr/local/lib/udev/rules.d` | Locally installed software. |
| `/run/udev/rules.d` | Rules that only last until reboot. |
| `/etc/udev/rules.d` | **Your** rules, as the administrator. |

All files ending in `.rules` are read together **in lexical order of their names**, whatever their directory; files with other endings are ignored. That's why rules files start with a number: `60-persistent-storage.rules` runs before `70-uaccess.rules`. A file in `/etc` replaces a packaged file with the same name, and a link to `/dev/null` with that name disables it.

```bash
ls /usr/lib/udev/rules.d
```

## Rule syntax

Each line is one rule: a comma-separated list of `KEY OPERATOR "value"` items. If every **match** item is true for the device, all its **assignment** items are applied. Lines starting with `#` are comments, and a backslash at the end of a line continues the rule on the next.

The operators decide whether an item matches or assigns:

| Operator | Meaning |
|---|---|
| `==` | Match if equal. |
| `!=` | Match if not equal (also true when the key doesn't exist). |
| `=` | Assign a value, replacing any earlier list. |
| `+=` | Add a value to a list, such as another symlink. |
| `-=` | Remove a value from a list. |
| `:=` | Assign a final value that later rules can't change. |

Values may use shell-style patterns: `*`, `?`, `[0-9]`, and `|` between alternatives. The most useful keys:

| Match key | Tests |
|---|---|
| `ACTION` | The event's action, for example `add`. |
| `KERNEL` | The kernel's name for the device, such as `vda` or `ttyUSB0`. |
| `SUBSYSTEM` | The device's subsystem: `block`, `net`, `tty`, `usb`, … |
| `DRIVER` | The driver bound to the device. |
| `ATTR{file}` | A sysfs attribute of the device itself. |
| `ENV{key}` | A device property, such as `DEVTYPE`. |
| `KERNELS`, `SUBSYSTEMS`, `DRIVERS`, `ATTRS{file}` | The same tests, but on the device **or any of its parents**. |

| Assignment key | Does |
|---|---|
| `SYMLINK` | Creates a symlink in `/dev` pointing to the device node. |
| `OWNER`, `GROUP`, `MODE` | Set the node's owner, group and permissions. |
| `ENV{key}` | Sets a property. |
| `RUN` | Runs a program once all rules have been processed. |
| `NAME` | Renames a **network interface**. It can't rename device nodes. |

Strings can include substitutions: `%k` is the kernel name and `%n` the kernel number (the digits at the end of the name).

> [!WARNING]
> The parent keys (`KERNELS`, `SUBSYSTEMS`, `DRIVERS`, `ATTRS`) in one rule must all match **the same** parent device. You can't combine an attribute of the USB device with one of its interface. `udevadm info -a` prints each parent as a separate block for exactly this reason: pick your parent keys from one block.

Here is a typical rule for a USB serial adapter. `0403:6001` is the FTDI FT232 chip, according to udev's own hardware database in `/usr/lib/udev/hwdb.d`:

```text
# Give my FTDI serial adapter a fixed name and let the dialout group use it.
SUBSYSTEM=="tty", ATTRS{idVendor}=="0403", ATTRS{idProduct}=="6001", SYMLINK+="ttyFTDI", GROUP="dialout", MODE="0660"
```

`SUBSYSTEM=="tty"` matches the serial port device itself, while `idVendor` and `idProduct` are attributes of its USB parent. Whatever number the kernel gives the port, `/dev/ttyFTDI` points to it.

## Checking rules with udevadm verify

`udevadm verify` checks rules files for mistakes in syntax, meaning and style, and exits with a non-zero status if it finds any. Here it catches a classic mistake, a match written with a single `=`. `--no-summary` leaves out the summary of how many files passed:

```console verify=output exit=1
$ cd "$(mktemp -d)"
$ printf '%s\n' 'SUBSYSTEM="block", KERNEL=="vda", SYMLINK+="demo-disk"' > demo.rules
$ udevadm verify --no-summary demo.rules
demo.rules:1 Invalid operator for SUBSYSTEM.
demo.rules: udev rules check failed.
```

A correct file produces no complaints and exit status 0. `udevadm verify` also points out style problems, such as a missing space after a comma, and reports `The line has no effect` for a rule that only matches and never assigns anything.

::exercise[fix-the-rule]

## Persistent names

Kernel names like `sda` depend on discovery order, so udev's packaged rules add stable names under `/dev/disk`:

| Directory | Based on |
|---|---|
| `/dev/disk/by-id` | The disk's model and serial number (or WWN). |
| `/dev/disk/by-uuid` | The UUID stored in the filesystem. |
| `/dev/disk/by-label` | The filesystem label. |
| `/dev/disk/by-partuuid` | The partition's UUID in a GPT table. |
| `/dev/disk/by-path` | Where the disk is attached: controller and port. |

They come from `60-persistent-storage.rules`, and you can read how. Here's the rule for virtio disks:

```console verify=output
$ grep 'disk/by-id/virtio-' /usr/lib/udev/rules.d/60-persistent-storage.rules
KERNEL=="vd*", ATTRS{serial}=="?*", ENV{ID_SERIAL}="$attr{serial}", SYMLINK+="disk/by-id/virtio-$env{ID_SERIAL}$env{.PART_SUFFIX}"
```

`ATTRS{serial}=="?*"` means "the device or a parent has a non-empty `serial` attribute". The VM's disk has an empty serial (try `cat /sys/block/vda/serial`), so it would get no `by-id` link at all, but it would still get a `by-path` link, because it's always attached at the same place. That's the idea you'll use in the next exercise.

This is also why `/etc/fstab` on a real system usually names filesystems with `UUID=…`: the UUID travels with the filesystem, whatever the disk is called today.

Network interfaces follow the same idea. Instead of `eth0`, `eth1` in discovery order, systemd's naming scheme builds names from where the card is attached, such as `enp0s1` (*en*: Ethernet, *p0*: PCI bus 0, *s1*: slot 1). The rule `80-net-setup-link.rules` and `.link` files (see `systemd.link(5)`) apply them, using `NAME`.

## Simulating events with udevadm test

`udevadm test` runs one simulated event for a device through all installed rules and prints what udev would do. The debug trace goes to stderr; the final properties go to stdout, so you can filter them:

```bash
udevadm test /sys/class/block/vda 2>/dev/null | grep DEVLINKS
udevadm test /sys/class/block/vda 2>&1 | grep -E 'SYMLINK|rules'
```

The first command shows the links udev would create for `vda`; the second shows which rule file and line added each one, which is the fastest way to debug a rule that doesn't fire.

> [!WARNING]
> In this version of udev (255), `udevadm test` run as root really creates the symlinks it computes, and writes to udev's database. Run it as yourself, without `sudo`: it then reports `Permission denied` for those steps but still shows every result.

To install a rule of your own, write it to `/etc/udev/rules.d` with `sudo`. On a real system you'd then run `sudo udevadm control --reload` and `sudo udevadm trigger` to apply it to existing devices, or simply re-plug the device. Here, `udevadm test` is how you see the effect.

::exercise[pci-path-rule]

## Watching events

On a real system, `udevadm monitor` prints events live as you plug and unplug things: `KERNEL` lines when the kernel sends a uevent, `UDEV` lines when udev has finished processing it. `udevadm settle` waits until udev has handled every queued event, which scripts use after `udevadm trigger`. Both need a running udev daemon and real hot-plug events, which this container doesn't have.

## What you learned

- The kernel announces devices with uevents; `systemd-udevd` runs them through rules to set permissions, create symlinks and rename network interfaces.
- Rules live in `/usr/lib/udev/rules.d` and `/etc/udev/rules.d` (yours) and run in lexical order of file name.
- A rule is comma-separated `KEY OP "value"` items: `==`/`!=` match, `=`/`+=`/`:=` assign; `ATTRS`, `KERNELS` and friends look at parents, all from one parent.
- Persistent names in `/dev/disk/by-id`, `by-uuid` and `by-path` come from udev rules, not from the kernel.
- `udevadm info -a` finds attributes to match, `udevadm verify` checks rules files, and `udevadm test` (as yourself) shows what a rule would do.
