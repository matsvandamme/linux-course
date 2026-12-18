# Devices in /sys

`lspci` and `lshw` don't have secret access to the hardware. Most of what they print, they read from **sysfs**, the filesystem mounted on `/sys`, where the kernel publishes every device it knows about, how the devices are connected and which driver runs each one. In this lesson you'll read it directly.

## A tree of kernel objects

Nothing in `/sys` is stored on disk. Each directory is an object inside the running kernel, and each file is an **attribute** of that object, generated when you read it. The kernel's sysfs documentation sets the rule that attributes "should be ASCII text files, preferably with only one value per file", which is why they're so easy to use from the shell.

The top level groups the same devices in several ways:

| Directory | What it holds |
|---|---|
| `/sys/devices` | The real device tree: every device, nested under the device it's attached to. |
| `/sys/bus` | One directory per bus type (`pci`, `usb`, `virtio`, …), each with `devices/` and `drivers/`. |
| `/sys/class` | Devices grouped by what they do: `block`, `net`, `tty`, `input`, `power_supply`, … |
| `/sys/block` | Whole disks; their partitions are subdirectories of each disk. Kept for compatibility. |
| `/sys/dev` | Devices indexed by `char/MAJOR:MINOR` and `block/MAJOR:MINOR`. |
| `/sys/module` | Kernel modules and their parameters. |

Only `/sys/devices` contains real directories. Everything under `/sys/bus`, `/sys/class`, `/sys/block` and `/sys/dev` is a **symlink** into it, so one device can be reached by several routes. The kernel's *sysfs rules* call `/sys/devices` "the only one valid place in sysfs where hierarchy can be examined".

## Following a device

Start with an old friend, `/dev/null`. From the last lesson you know it's character device 1:3, and `/sys/dev` turns those numbers into a place in the tree:

```console verify=output
$ readlink /sys/dev/char/1:3
../../devices/virtual/mem/null
$ ls /sys/devices/virtual/mem/null
dev
subsystem
uevent
$ cat /sys/devices/virtual/mem/null/dev
1:3
$ cat /sys/devices/virtual/mem/null/uevent
MAJOR=1
MINOR=3
DEVNAME=null
DEVMODE=0666
```

Three files tell the whole story:

- `dev` holds the device number: the numbers the node in `/dev` must carry to reach this device.
- `subsystem` is a link to the class or bus the device belongs to; here, `mem`.
- `uevent` holds the properties the kernel sends to user space when the device appears: its numbers, its name in `/dev`, and its default permissions.

`null` lives under `devices/virtual` because it isn't attached to any hardware at all.

## Real hardware: block devices

Disks are more interesting, because they sit at the end of a chain of real devices. `/sys/block` lists every disk, and each entry is a symlink into the device tree:

```bash
ls /sys/block
readlink -f /sys/block/vda
```

The full path of `vda` reads like an address, from the outside in: the platform's PCI host controller, a PCI device, a virtio device on the virtio bus (named `virtio` plus a number), and finally `block/vda`. Each step is a parent device, and the `device` link in a disk's directory points one step up.

A disk's directory is full of attributes. A few useful ones:

| Attribute | Meaning |
|---|---|
| `size` | Size in **512-byte sectors**, always, whatever the disk's real sector size. |
| `ro` | 1 if the disk is read-only. |
| `removable` | 1 for removable media such as SD cards. |
| `queue/logical_block_size` | The smallest unit the disk accepts, in bytes. |
| `queue/rotational` | 1 for a spinning disk, 0 for flash. |
| `vda1/` | A partition, with its own `start` and `size`. |

```bash
cat /sys/block/vda/size /sys/block/vda/ro
cat /sys/block/vda/queue/logical_block_size
```

> [!WARNING]
> The 512 in `size` is fixed by the kernel (its `SECTOR_SHIFT` is 9), even on disks with 4096-byte sectors. Forgetting to multiply is the classic mistake: the number looks like bytes but is 512 times too small. `lsblk -b` shows the size in bytes for comparison.

> [!NOTE]
> Don't trust `queue/rotational` blindly on a VM. The virtio disk here reports `1`, as if it spun, because it doesn't tell the guest what kind of storage is behind it.

::exercise[disk-size]

## Buses and drivers

Each bus directory lists its devices and its drivers, which is where you can watch the binding from the first lesson. On the PCI bus, a device's `vendor`, `device` and `class` attributes are the IDs `lspci -nn` showed, and its `driver` link names the driver that claimed it. Here `lspci -D` (which adds the domain to the address) finds the Ethernet controller's address for you:

```bash
ls /sys/bus/pci/devices
net=$(lspci -D -d ::0200 | cut -d' ' -f1)
echo "$net"
cat /sys/bus/pci/devices/$net/vendor /sys/bus/pci/devices/$net/device /sys/bus/pci/devices/$net/class
readlink /sys/bus/pci/devices/$net/driver
ls /sys/bus/pci/drivers/virtio-pci
```

Here every virtio device is bound to the `virtio-pci` driver, whose directory in turn lists the devices it drives. That driver's only job is to create a device on the next bus, `virtio`, where the specific drivers take over:

```bash
ls /sys/bus/virtio/devices
readlink /sys/bus/virtio/devices/virtio0/driver
```

The `virtio_net` driver handles the network device and `virtio_blk` the disks. So a single piece of virtual hardware is driven in two layers: PCI transport below, device type above. That's why `vda`'s direct parent is a virtio device, not the PCI device.

> [!TIP]
> Following `..` from a device to its parent is fragile, because the depth of the chain may change between kernels. The kernel's sysfs rules ask programs to walk up until they find a parent with the `subsystem` they need. That's what `udevadm info -a` does for you, as you'll see next.

::exercise[disk-parent]

## udevadm info: sysfs, organised

`udevadm info` reads the same sysfs data and the udev database and prints it tidily. You can name a device by its `/dev` node or its `/sys` path. `-q path` prints just its path inside `/sys`, and `-q property` prints its properties:

```console verify=output
$ udevadm info -q path /dev/null
/devices/virtual/mem/null
$ udevadm info -q property --property=SUBSYSTEM,MAJOR,MINOR /dev/null
MAJOR=1
MINOR=3
SUBSYSTEM=mem
```

`-a` (`--attribute-walk`) starts at the device and walks up through every parent, printing each one's attributes in the form udev rules use. For `null` the walk is short, because it has no parents:

```console verify=output
$ udevadm info -a /dev/null

Udevadm info starts with the device specified by the devpath and then
walks up the chain of parent devices. It prints for every device
found, all possible attributes in the udev rules key format.
A rule to match, can be composed by the attributes of the device
and the attributes from one single parent device.

  looking at device '/devices/virtual/mem/null':
    KERNEL=="null"
    SUBSYSTEM=="mem"
    DRIVER==""

```

For a disk it's long. There's no `/dev/vda` node in this container, so give the sysfs path instead and page through the result:

```bash
udevadm info /sys/block/vda
udevadm info -a /sys/block/vda | less
```

You'll see `vda` itself, then its virtio device with `DRIVERS=="virtio_blk"`, then a PCI device with `DRIVERS=="virtio-pci"` and `ATTRS{vendor}=="0x1af4"`, and so on up to the PCI host controller and the platform. Keep this command in mind: it's how you'll find attributes to match in the udev lesson.

> [!LIMITATION]
> `udevadm info` normally also shows what the udev daemon added, such as `ID_SERIAL`, `ID_FS_UUID` and the `/dev/disk/by-…` links. No udev daemon runs in this container, so you only see what the kernel itself reports.

## What you learned

- `/sys` is a live view of kernel objects: directories are devices, files are one-value attributes.
- `/sys/devices` is the one real tree; `/sys/bus`, `/sys/class`, `/sys/block` and `/sys/dev` are symlinks into it.
- Block devices report `size` in 512-byte sectors; the `device` link leads to the parent device and `driver` names the bound driver.
- `udevadm info` (`-q path`, `-q property`, `-a`) prints a device's properties and walks its parents' attributes.
