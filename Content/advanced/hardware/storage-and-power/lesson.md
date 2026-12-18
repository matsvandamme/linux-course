# Disks, sensors and power

A system administrator asks the hardware three practical questions: *which disk is this, and is it healthy? How hot is the machine running? Is it on battery?* Linux answers all three through the kernel interfaces you've learned, plus a few tools that read them. This container runs in a virtual machine, so some answers are honestly empty. You'll learn where the answers live, what an empty answer means, and write a tool that works on a real laptop.

## Disk identity with lsblk

`lsblk` lists block devices as a tree of disks and their partitions, built from `/sys/block` and, on a normal system, udev's database. `-d` shows only whole disks, and `-o` picks the columns:

```bash
lsblk
lsblk -d -o NAME,MAJ:MIN,TYPE,SIZE,RO,RM,ROTA
lsblk -d -o NAME,MODEL,SERIAL,WWN
```

| Column | Meaning |
|---|---|
| `TYPE` | `disk`, `part` (partition), `rom`, `loop`, `lvm` and so on. |
| `RO` | 1 if the kernel treats the device as read-only. |
| `RM` | 1 for removable media. |
| `ROTA` | 1 for a rotational (spinning) disk, 0 for flash. |
| `MODEL`, `SERIAL`, `WWN` | The disk's identity: model name, serial number and *World Wide Name*. |

Here you'll find `vda`, the VM's main disk, with one partition `vda1` holding your files; `vdb`, a smaller read-only disk that belongs to Docker Desktop's VM; and empty `nbd` (*network block device*) entries, which are unused placeholders. `lsblk` leaves out RAM disks (block major 1) unless you add `--all`.

The identity columns are blank here. A physical disk reports its model, serial number and often a WWN, and that's how you tell two identical-looking disks apart: the serial number is printed on the label, and `/dev/disk/by-id` links are built from it. The virtio disks were given no serial, so there's nothing to report. Remember also from the sysfs lesson that `ROTA` is 1 here only because the virtual disk doesn't say otherwise.

> [!TIP]
> Before you wipe or partition a disk on a real machine, confirm its identity with `lsblk -o NAME,SIZE,MODEL,SERIAL`. Names like `sdb` can change between boots; a serial number can't.

::exercise[disk-inventory]

## Disk health with SMART

Most hard disks and SSDs monitor themselves with **SMART** (*Self-Monitoring, Analysis and Reporting Technology*): counters for reallocated sectors, power-on hours, temperature, wear and errors. `smartctl`, from the smartmontools package, reads them:

| Command | Shows |
|---|---|
| `sudo smartctl -i /dev/sda` | Identity: model, serial, firmware, capacity, and whether SMART is supported and enabled. |
| `sudo smartctl -H /dev/sda` | The disk's own overall health verdict. |
| `sudo smartctl -a /dev/sda` | All SMART information, including the attribute table and error log. |
| `sudo smartctl -t short /dev/sda` | Starts a short self-test inside the disk. |

`smartctl` sends commands through the disk's device node, so it needs one. Try it on the VM's disk:

```bash
sudo smartctl -i /dev/vda
```

It answers `/dev/vda: Unable to detect device type` and asks for `-d`. That's because there's no `/dev/vda` in this container (Docker gives containers their own small `/dev`), and even a node made with `mknod` couldn't be opened, as you saw in the device files lesson.

> [!LIMITATION]
> SMART can't be shown here. A virtio disk is a file on your Mac, so there is no drive firmware collecting health data, and the container couldn't reach the disk even if there were. On a Linux machine with a SATA or NVMe disk, `sudo smartctl -H /dev/sda` (or `/dev/nvme0`) should report `PASSED`; watch for growing *reallocated* or *pending* sector counts and, on SSDs, the *percentage used* wear indicator.

## Temperatures and fans: hwmon and sensors

Chips that measure temperatures, voltages and fan speeds register with the kernel's **hwmon** (*hardware monitoring*) subsystem. Each chip appears as `/sys/class/hwmon/hwmonN`, with a `name` file and one file per reading, in fixed units defined by the kernel:

| File | Reading | Unit |
|---|---|---|
| `temp1_input` | Temperature | millidegrees Celsius (`45000` is 45 °C) |
| `in0_input` | Voltage | millivolts |
| `fan1_input` | Fan speed | revolutions per minute |

`sensors`, from lm-sensors, reads that interface and prints it with labels and limits. Here it finds nothing:

```console verify=output exit=1
$ sensors
No sensors found!
Make sure you loaded all the kernel drivers you need.
Try sensors-detect to find out which these are.
```

The reason is simple: there's no `/sys/class/hwmon` at all. The hwmon subsystem isn't present in this VM's kernel, which makes sense for virtual hardware with no sensor chips to read. On a real machine, `sensors` lists blocks such as `coretemp-isa-0000` (Intel CPU temperatures) or `nvme-pci-0100` (an NVMe drive's temperature), and `cat /sys/class/hwmon/hwmon*/temp1_input` shows the raw millidegree values behind them.

## Power supplies and batteries

Batteries, AC adapters and USB chargers appear in the **power_supply** class: one directory per supply in `/sys/class/power_supply`, such as `BAT0` or `AC`. Its attributes are documented in the kernel's ABI files:

| File | Values |
|---|---|
| `type` | `Battery`, `UPS`, `Mains`, `USB` or `Wireless` |
| `status` | For batteries: `Charging`, `Discharging`, `Not charging`, `Full` or `Unknown` |
| `capacity` | Charge level in percent, 0 to 100 |
| `online` | For adapters: 1 when plugged in |
| `present` | 1 if a battery is present |

Desktop tools such as `upower` and the battery icon in your panel get their numbers from this interface. In this VM the class exists but is empty:

```console verify=output
$ ls -A /sys/class/power_supply | wc -l
0
```

An empty `power_supply` class is also what you'd see on a desktop PC without a UPS; a laptop always has at least a battery and an adapter. So a script that reports batteries must handle *none* gracefully, and the best way to test it is against a directory laid out like a laptop's sysfs.

::exercise[battery-report]

## ACPI and the firmware tables

On PCs, the firmware describes the machine to the operating system. **ACPI** tables tell the kernel about power buttons, lids, batteries, thermal zones and sleep states; **SMBIOS/DMI** tables carry the maker, model, serial number and BIOS version that `dmidecode` prints. The kernel exposes them under `/sys/firmware` (`/sys/firmware/acpi`, `/sys/firmware/dmi/tables`) and, for older ACPI interfaces, `/proc/acpi`.

```console verify=output
$ sudo dmidecode
# dmidecode 3.5
# No SMBIOS nor DMI entry point found, sorry.
```

> [!LIMITATION]
> Docker masks `/sys/firmware` in every container (it's an empty directory here), so `dmidecode` finds no tables, and you can't tell from inside whether the VM provides any. `/proc/acpi` doesn't exist in this VM's kernel. On a physical Linux PC, `sudo dmidecode -t system` shows the manufacturer, product name and serial number, `ls /sys/firmware/acpi/tables` lists the ACPI tables, and the power button, lid and battery appear as ACPI devices in `/sys/bus/acpi/devices`.

## What you learned

- `lsblk -d -o NAME,SIZE,RO,ROTA,MODEL,SERIAL` identifies whole disks; serial numbers and WWNs, not names like `sda`, identify a physical disk.
- `smartctl -i`, `-H` and `-a` read a disk's built-in SMART health data through its device node.
- hwmon chips appear in `/sys/class/hwmon` with readings in fixed units (millidegrees, millivolts, RPM), and `sensors` formats them.
- Batteries and adapters are in `/sys/class/power_supply`, with `type`, `status` and `capacity` files; firmware tables (ACPI, DMI) are under `/sys/firmware`, which containers can't see.
