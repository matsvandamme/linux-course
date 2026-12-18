# Drivers, modules and firmware

The kernel can't contain every driver for every device ever made, at least not in memory all at once. Linux solves this with **loadable modules**: drivers that sit on disk until a device needs them. Many devices also need **firmware**, a program that runs on the device itself. In this lesson you'll see where drivers live, how the right one is loaded automatically, and why none of that can happen inside this container.

## Built-in or loadable

A driver can be part of the kernel in two ways, decided when the kernel is compiled:

- **Built in**: compiled into the kernel image itself, so it's always present from the moment the kernel starts. Drivers needed to reach the root filesystem are often built in.
- **Loadable module**: compiled into a separate `.ko` file under `/lib/modules/<kernel version>/kernel/`, loaded into the running kernel when needed and removable when it isn't.

General-purpose distributions such as Ubuntu build most drivers as modules, so one kernel package supports thousands of devices while only loading the few each machine has. Docker Desktop's VM kernel is the opposite: it's built for exactly one kind of virtual machine, so its drivers, the virtio ones included, are built in.

Whichever way it got there, a driver is visible in sysfs once it has bound to a device:

```bash
readlink /sys/bus/virtio/devices/virtio0/driver
ls /sys/bus/virtio/drivers
```

::exercise[disk-driver]

## Loaded modules: lsmod and /proc/modules

`lsmod` lists the modules currently loaded. It's a tidy view of `/proc/modules`: the name, the size in bytes, how many users the module has and which other modules depend on it.

```bash
lsmod
cat /proc/modules
```

Here you'll see a handful of modules that Docker Desktop adds to its VM for its own features, such as file sharing with your Mac. The exact list depends on your Docker Desktop version and settings. On Docker Desktop each line in `/proc/modules` ends with `(O)`: that's the kernel's taint flag for an *externally built*, or out-of-tree, module, one that isn't part of the official kernel source.

What you won't see is any driver for the hardware you met in this module. `virtio_net` and `virtio_blk` are running, but they're built in, so they're not loadable modules and `lsmod` never lists them. That's the most common misunderstanding about `lsmod`: it shows loaded *modules*, not all drivers.

`/sys/module` shows both kinds, with a difference you can test:

```console verify=output
$ ls /sys/module/virtio_blk
parameters
uevent
$ ls /sys/module/virtio_blk/parameters
num_request_queues
poll_queues
queue_depth
```

A built-in driver appears in `/sys/module` only if it has a version or at least one parameter, and it has no `refcnt` or `initstate` file. A loadable module always appears there, with `initstate` (`live` once loaded) and its sizes in `coresize` and `initsize`. Compare with one of the loaded modules from `lsmod`:

```bash
ls /sys/module/$(awk 'NR == 1 { print $1 }' /proc/modules)
```

Module **parameters** are settings a driver accepts, such as `queue_depth` above. Each one is a file in `parameters/`, and some can be changed at run time by writing to them.

::exercise[loaded-modules]

## How the right module gets loaded

On a normal Ubuntu system nobody types `modprobe` for each new device. The chain looks like this:

1. When the kernel finds a device, its uevent carries a **modalias**: the device's IDs encoded as a string. You can read it in sysfs, for example the virtio network controller's `modalias` file (on Apple silicon, `/sys/bus/pci/devices/0000:00:01.0/modalias`) holds `pci:v00001AF4d00001041…`: vendor `1AF4`, device `1041`, then subsystem and class.
2. Every module declares which modaliases it handles, and `depmod` collects them into `/lib/modules/<version>/modules.alias`.
3. udev's rule `80-drivers.rules` loads the matching module for every new device with a modalias:

```console verify=output
$ grep MODALIAS /usr/lib/udev/rules.d/80-drivers.rules
ENV{MODALIAS}=="?*", RUN{builtin}+="kmod load"
```

`modprobe` is the tool behind that: it looks a name or alias up, loads the module's dependencies first (from `modules.dep`), and then the module itself. Some options you'll use on a real system:

| Command | Does |
|---|---|
| `modinfo NAME` | Shows a module's file, description, licence, aliases and parameters. |
| `sudo modprobe NAME` | Loads a module and everything it depends on. |
| `sudo modprobe NAME param=value` | Loads it with a parameter. |
| `sudo modprobe -r NAME` | Removes it, and dependencies that are no longer used. |
| `modprobe -n -v NAME` | A dry run: shows what would be loaded. |

Permanent settings go into files in `/etc/modprobe.d/`: `options NAME param=value` sets parameters, and `blacklist NAME` stops a module from being loaded automatically by its alias. Modules listed in `/etc/modules-load.d/*.conf` are loaded at every boot.

## What happens in this container

Try the tools anyway; the errors tell the story.

```console verify=output exit=1
$ modinfo virtio_net
modinfo: ERROR: Module virtio_net not found.
```

```console verify=output exit=2
$ ls /lib/modules
ls: cannot access '/lib/modules': No such file or directory
```

`modinfo` and `modprobe` look everything up in `/lib/modules/$(uname -r)`, and that directory doesn't exist: the container's files come from an Ubuntu image, but the kernel comes from Docker Desktop, and no Ubuntu package contains modules for it. `sudo modprobe loop` fails the same way, with `Module loop not found in directory /lib/modules/` followed by the kernel version.

Even with the right `.ko` file, loading would fail. Loading code into the kernel requires the `CAP_SYS_MODULE` capability, and Docker doesn't grant it, not even to root in the container:

```console verify=output exit=1
$ sudo capsh --has-p=cap_sys_module
cap[cap_sys_module] not permitted
```

That's deliberate: a module runs with the kernel's full power, so a container that could load one would own the whole VM and every other container in it.

> [!LIMITATION]
> You can't load, remove or inspect modules with `modinfo` here. On your own Ubuntu machine, try `lsmod | head`, `modinfo e1000e` (an Intel Ethernet driver, if your machine has one) and `ls /lib/modules/$(uname -r)/kernel/drivers` to see the real thing.

## Firmware

Many devices contain their own processor: Wi-Fi chips, GPUs, Bluetooth controllers, even some SSDs. The program that runs there is **firmware**. Some devices keep it in flash, but many expect the driver to upload it every time the device starts, so the driver asks the kernel's firmware loader for a file by name.

The loader looks for that file in these places, in order (where `<version>` is the running kernel's version):

1. a custom path, if one was set with the `firmware_class.path=` boot option;
2. `/lib/firmware/updates/<version>/`
3. `/lib/firmware/updates/`
4. `/lib/firmware/<version>/`
5. `/lib/firmware/`

On Ubuntu the files come from the `linux-firmware` package. The firmware loader is built into this kernel, and its one parameter is the custom path:

```console verify=output
$ ls /sys/module/firmware_class/parameters
path
```

Firmware files are usually distributed by the hardware maker as binary *blobs*, without source code, which is why some distributions keep them in a separate non-free area.

> [!LIMITATION]
> There's no `/lib/firmware` in this container, and `apt-cache policy linux-firmware` shows the package isn't installed. Virtio devices need no firmware: the hypervisor implements them directly. On a real machine, look in `/lib/firmware` for directories named after vendors and drivers, such as `iwlwifi-*` files for Intel Wi-Fi.

## What you learned

- Drivers are either built into the kernel image or loadable modules (`.ko` files under `/lib/modules/<version>`).
- `lsmod` (from `/proc/modules`) lists only loadable modules; `/sys/module` and each device's `driver` link show built-in drivers too.
- Devices announce a modalias, udev runs `kmod load`, and `modprobe` finds the module in `modules.alias` and loads its dependencies; `modinfo` describes a module and `/etc/modprobe.d` configures them.
- Loading modules needs `CAP_SYS_MODULE`, which containers don't get; firmware blobs are loaded by drivers from `/lib/firmware`.
