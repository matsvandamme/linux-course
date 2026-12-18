# How Linux talks to hardware

Every keystroke, packet and disk block passes through hardware that no ordinary program is allowed to touch. In this module you'll follow that path from the devices themselves, through the kernel's drivers, out to the files and tools you use every day. This first lesson draws the map: who talks to the hardware, how devices are found, and what's really underneath this course's Linux system.

## Only the kernel touches hardware

A modern CPU runs code in at least two modes. In **kernel mode** code may do anything: program a disk controller, read device registers, change memory mappings. In **user mode**, where your shell and every program you start run, those instructions are forbidden. A user program that wants to read a file or send a packet must ask the kernel with a **system call**, and the kernel does the work on its behalf.

The kernel code that knows how to operate one particular kind of device is a **driver**. The network driver knows the registers of one network chip, the disk driver speaks one storage protocol. Everything above the driver, from the filesystem to your browser, works with generic ideas such as *a block device* or *a network interface*, never with chip registers.

That split is why Linux runs the same programs on a laptop, a Raspberry Pi and a cloud server: only the drivers change.

## Buses and enumeration

Devices hang off **buses**: PCI Express inside the computer, USB for things you plug in, I²C for small sensors, and others. At boot, and again whenever something is plugged in, the kernel **enumerates** each bus: it asks every slot what's there. A PCI device answers from its *configuration space* with a few numbers:

- a **vendor ID**, a 16-bit number assigned to the manufacturer;
- a **device ID**, chosen by that vendor for the product;
- a **class code**, which says what kind of device it is (`0200` is an Ethernet controller, `0106` a SATA controller, `0300` a display controller).

The kernel creates a device object for each answer and then **binds a driver**. Every driver carries a table of the IDs it supports. The bus compares the new device's IDs with each driver's table, and on a match it calls the driver's `probe` function, which initialises the device. Load a driver later and the bus repeats the search for any devices still without one. You'll see the results of this matching in `/sys` in a later lesson.

## Listing PCI devices with lspci

`lspci` lists every device on the PCI buses. On its own it prints names; `-nn` adds the class and the `[vendor:device]` numbers:

```bash
lspci
lspci -nn
```

You can filter with `-d vendor:device:class`, leaving out the parts you don't care about. Here is just the Ethernet controller, class `0200`, with the slot number cut off:

```console verify=output
$ lspci -nn -d ::0200 | cut -d' ' -f2-
Ethernet controller [0200]: Red Hat, Inc. Virtio 1.0 network device [1af4:1041] (rev 01)
```

The names don't come from the device: it only reports numbers. `lspci` looks them up in the PCI ID database, which Ubuntu installs as `/usr/share/misc/pci.ids`:

```console verify=output
$ grep -E '^(1af4|8086|10de|10ec) ' /usr/share/misc/pci.ids
10de  NVIDIA Corporation
10ec  Realtek Semiconductor Co., Ltd.
1af4  Red Hat, Inc.
8086  Intel Corporation
```

Two more options are worth knowing. `lspci -k` adds the **kernel driver in use** for each device, and `lspci -t` draws the bus as a tree. In this container `lspci -k` first warns `Unable to load libkmod resources`: it's looking for the kernel's module files, which don't exist here. The *drivers and modules* lesson explains why.

::exercise[network-vendor]

## USB devices with lsusb

`lsusb` does the same for USB, showing each device as `Bus NNN Device NNN: ID vendor:product name`. Every USB controller appears as a **root hub** from vendor `1d6b`, the Linux Foundation, because the kernel itself presents each controller as a hub:

```console verify=output
$ lsusb -d 1d6b:0002
Bus 001 Device 001: ID 1d6b:0002 Linux Foundation 2.0 root hub
```

`lsusb -t` prints the tree of hubs and ports with the driver of each. Here that driver is `vhci_hcd`, the *virtual host controller* of USB/IP, which lets a machine use USB devices attached to another computer over the network. No USB socket is involved at all.

## The whole picture with lshw

`lshw` (*list hardware*) combines information from `/proc`, `/sys` and the buses into one tree. It needs root for a complete picture and warns you without it:

```bash
sudo lshw -short
sudo lshw -businfo
sudo lshw -short -class disk -class network
```

- `-short` prints one line per device with its *hardware path*, such as `/0/100/6/0`, which records where it sits in the tree.
- `-businfo` prints the **bus address** instead: `pci@0000:00:01.0` means PCI domain `0000`, bus `00`, slot `01`, function `0`. Devices on other buses get their own form, such as `cpu@0` or `virtio@2`.
- `-class` limits the output to one kind of hardware.

In `-businfo` output, a disk such as `vda` appears directly under the controller it's attached to.

::exercise[disk-bus-address]

## What a virtual machine exposes

Look again at the full `lspci -nn` list and something stands out: apart from one `Apple Inc.` host bridge, almost every device is a `Red Hat, Inc. Virtio …` device from vendor `1af4`. There is no Intel network chip and no NVMe controller, because this isn't your Mac's hardware.

Docker Desktop runs a small Linux **virtual machine** on your Mac, using Apple's virtualization framework or Docker's own VMM, and every container, including this one, shares that VM's kernel. The VM's devices are invented by the hypervisor. It could pretend to be a real Intel network card, but emulating every register of real hardware is slow. Instead it offers **virtio** devices, designed from the start for virtual machines: the driver and the hypervisor exchange requests through shared rings of buffers, and only a few operations need the hypervisor's attention. This cooperation between a guest that *knows* it's virtual and its host is called **paravirtualisation**.

To the guest's kernel, virtio devices are still ordinary PCI devices that use interrupts and DMA. The VIRTIO specification defines their numbers: vendor ID `1AF4`, and a PCI device ID of `0x1040` plus the virtio device type. Network is type 1, so `1041`; block is type 2, so `1042`; console is 3, the entropy source is 4 and the memory balloon is 5. Now you can read the list: a network card, a console, disks, file-system shares from your Mac (`105a`, type 26), a socket device for talking to the host (`1053`, type 19), a random number generator and a balloon that lets the host reclaim memory.

> [!LIMITATION]
> This container sees the Docker Desktop VM's virtual hardware, never your Mac's. The exact list depends on your Mac and Docker Desktop's settings; for example, each file-sharing directory can add a *Virtio file system* device. On a physical PC, `lspci` lists real chips instead: typically a host bridge, a VGA or 3D controller from a vendor such as Intel (`8086`), AMD or NVIDIA (`10de`), USB controllers, a SATA or NVMe storage controller, and Ethernet or Wi-Fi controllers from vendors such as Intel or Realtek (`10ec`). The vendor IDs above come from the PCI ID database you just searched.

One more VM detail: the `eth0` you see in this container isn't the virtio network card at all. Docker gives each container a virtual Ethernet pair, so `/sys/class/net/eth0` has no `device` link to any PCI device. The real virtio card belongs to the VM itself, outside your container's network namespace.

## What you learned

- Only the kernel, through its drivers, touches hardware; programs ask it with system calls.
- The kernel enumerates buses, reads each device's vendor, device and class IDs, and binds the driver whose ID table matches.
- `lspci -nn`, `lsusb` and `sudo lshw -short` or `-businfo` list devices with their IDs and bus addresses; names come from ID databases.
- This course runs on a VM's paravirtualised **virtio** devices (vendor `1af4`), not on your Mac's hardware.
