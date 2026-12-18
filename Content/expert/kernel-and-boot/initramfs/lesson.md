# Building an initramfs

The kernel can't be expected to know how to unlock your encrypted disk, assemble your RAID array or load the driver for your particular storage controller. So the boot loader hands it a second file next to the kernel: a small, self-contained mini system called the **initramfs** (*initial RAM filesystem*). The kernel unpacks it into memory and runs a program from it, and that program's job is to get the real root filesystem mounted. In this lesson you'll learn what the kernel does with it, read Ubuntu's real one, and **build one yourself** with BusyBox and `cpio`.

## What the kernel does with it

At boot, before any disk is touched, the kernel mounts a special in-memory filesystem called **rootfs** as `/`. The kernel documentation says: "Rootfs is a special instance of ramfs (or tmpfs, if that's enabled), which is always present in Linux systems." Everything then happens inside it:

1. The kernel **unpacks** the initramfs archive into rootfs. Its format is a `cpio` archive, and the kernel does the unpacking itself, with no external tools.
2. If rootfs now contains a file `/init`, the kernel **runs it as process 1**. (`rdinit=` on the kernel command line picks another program instead: "Run specified binary instead of /init from the ramdisk".) If there's no `/init`, the kernel "will fall through to the older code to locate and mount a root partition" and runs `/sbin/init` from there.
3. `/init` does the early work: load drivers, find the real root device, mount it somewhere, and finally **hand over** to the real init on it. The common tools for that last step are `switch_root` (BusyBox) and `run-init` (Ubuntu). The initramfs's own files are then gone.

Nothing in rootfs survives on disk, and all of it lives in RAM, which is why the initramfs is kept small.

### Why distributions need it

A general-purpose distribution ships **one** kernel for millions of different machines, with drivers as loadable modules (see *Drivers, modules and firmware* in the hardware module). But the modules sit on the root filesystem, and you need the right driver to reach the root filesystem. The initramfs breaks that circle: it contains the modules needed to boot *this* machine, plus whatever else the root requires:

- the disk or controller driver (NVMe, SATA, virtio, USB storage);
- LVM, software RAID or disk encryption tools to assemble and unlock the root volume;
- network drivers and clients, when the root is on NFS or iSCSI;
- a resume hook for hibernation, and a place to fall back to a rescue shell.

### The format

The archive uses the **newc** variant of `cpio` ("new ASCII" format). Every entry is a short ASCII header that starts with the magic number `070701`, then the file name and data. The header also carries the mode, owner and, for device nodes, the major and minor numbers, which is what lets an initramfs contain `/dev` entries. The archive is usually compressed: gzip in the kernel documentation, though kernels also accept the newer algorithms they were built for. Ubuntu's own images use zstd; the setting is `COMPRESS=zstd` in `/etc/initramfs-tools/initramfs.conf`.

An image can also be **several archives glued together** with `cat`. The kernel unpacks them in turn. On x86, the boot loader's image typically starts with an *uncompressed* cpio holding CPU microcode, which the kernel reads very early, followed by the normal compressed archive. The kernel's microcode documentation describes it: "microcode in (uncompressed) cpio format followed by the (possibly compressed) initrd image", at paths such as `kernel/x86/microcode/GenuineIntel.bin` or `AuthenticAMD.bin`. You can build such an image right here, take it apart again, and find where its second part starts. Read the explanation below the block:

```console verify=output
$ cd $(mktemp -d)
$ mkdir -p early/kernel/x86/microcode main/etc
$ echo demo > early/kernel/x86/microcode/GenuineIntel.bin
$ echo demo > main/etc/hostname
$ (cd early && find . | cpio -o -H newc -R 0:0 2>/dev/null) > early.cpio
$ (cd main && find . | cpio -o -H newc -R 0:0 2>/dev/null | gzip) > main.cpio.gz
$ cat early.cpio main.cpio.gz > combined.img
$ lsinitramfs combined.img | sort
.
.
etc
etc/hostname
kernel
kernel/x86
kernel/x86/microcode
kernel/x86/microcode/GenuineIntel.bin
$ unmkinitramfs combined.img out
$ ls out
early
main
$ file -b combined.img
ASCII cpio archive (SVR4 with no CRC)
$ skip=$(cpio -t < combined.img 2>&1 >/dev/null | awk '/blocks/ { print $1 }')
$ dd if=combined.img bs=512 skip=$skip status=none | file -b - | cut -d, -f1
gzip compressed data
```

What each part did:

- **`cpio -o -H newc -R 0:0`**: `-o` (*create*, reading file names from standard input), `-H newc` (the format) and `-R 0:0` (*owner*: record every entry as owned by user 0, group 0, whoever you are). `find .` supplies the names; a parent directory must come before its contents, which plain `find` guarantees, but `find -depth` (which `cpio`'s own examples sometimes use) breaks an initramfs.
- **`lsinitramfs`** (from `initramfs-tools-core`) lists an image whatever its compression, and prints both parts of the combined image; `sort` just makes the order stable.
- **`unmkinitramfs`** extracts it, one directory per part (`early` and `main`). It copes with exactly the layout you built: "an early (uncompressed) initramfs with system firmware … prepended to the regular compressed initramfs". Run it as root if the image contains device nodes, since an ordinary user can't create them (you'd see `Cannot mknod`).
- **`file -b combined.img`** identifies only the *first* part: plain cpio. To identify the compression of the second part, find where the first one ends. `cpio -t` lists an archive and reports its length in 512-byte blocks on stderr (`2>&1 >/dev/null` keeps just that message). `dd` skips that many blocks, and `file -b -` (`-b` leaves out the file name, `-` means standard input) identifies the bytes that follow. The first bytes of each compression format differ (gzip `1f 8b`, xz `fd 37 7a 58 5a`, zstd `28 b5 2f fd`), which is what `file` recognises.

::exercise[inspect-sample]

## How Ubuntu builds its initramfs

On Ubuntu the image is not made by hand. The package **initramfs-tools** provides `mkinitramfs` (builds an image), `update-initramfs` (rebuilds the image for installed kernels, called by the kernel package's install hook) and the inspection tools `lsinitramfs` and `unmkinitramfs`. A real image lives at `/boot/initrd.img-<release>`, and you'd inspect it with `lsinitramfs /boot/initrd.img-$(uname -r)`. Its settings are in `/etc/initramfs-tools/initramfs.conf`:

```console verify=output
$ grep -E '^(MODULES|BUSYBOX|COMPRESS)=' /etc/initramfs-tools/initramfs.conf
MODULES=most
BUSYBOX=auto
COMPRESS=zstd
```

`MODULES=most` puts "most" filesystem and storage drivers into the image (the alternative `dep` takes only what this machine needs), and `BUSYBOX=auto` lets the build use BusyBox when it's installed.

The tools are installed here, and their working parts too: the build **hooks** that run when an image is made, the **scripts** that run inside it at boot, and the actual `/init`.

```bash
ls /usr/share/initramfs-tools
ls /usr/share/initramfs-tools/hooks
ls /usr/share/initramfs-tools/scripts
```

- **Hooks** (`/usr/share/initramfs-tools/hooks` and `/etc/initramfs-tools/hooks`) run when the image is *built*. They choose what goes in: copy a program and its libraries, add modules. In the words of `initramfs-tools(7)`: they "are responsible for including all the necessary components in the image itself."
- **Boot scripts** (the directories under `scripts/`, with names like `init-top`, `local-premount` and `local-bottom`) are included in the image and run at *boot*, in a fixed order, before the root is mounted.
- **`/usr/share/initramfs-tools/init`** is the shell script that becomes the image's `/init`.

Take a look at that `/init`. It's the same kind of program you're about to write, just with more care. It begins by creating directories and mounting `/sys` and `/proc`, then reads the kernel command line for parameters such as `root=`, `init=`, `ro` and `break=`, and works through its phases, pausing at each `maybe_break` so `break=` can drop you into a shell. The names of the phases:

```console verify=output
$ head -n 1 /usr/share/initramfs-tools/init
#!/bin/sh
$ grep '^maybe_break' /usr/share/initramfs-tools/init | awk '{ print $2 }'
top
modules
premount
mount
mountroot
bottom
init
$ grep -o 'exec run-init' /usr/share/initramfs-tools/init
exec run-init
```

The last line of `/init` is `exec run-init …`: it replaces itself with the real init on the newly mounted root. `break=premount` on the kernel command line stops at `maybe_break premount`, before the root is mounted, the usual way to debug a machine that can't find its root.

> [!LIMITATION]
> This container has no initramfs to inspect (`/boot` is empty; the VM's kernel was started by its hypervisor, not by GRUB with an `initrd`). `mkinitramfs` can't build one either, because it needs the kernel's modules in `/lib/modules/<release>`, and that directory doesn't exist here. What's installed is the *tooling*, which is why you'll build an image by hand next.

## Build one yourself

A working initramfs needs very little: a program to run as `/init`, and whatever that program needs. A **static** program, one with no shared libraries, is the easiest, because there's no libc or loader to bring along. **BusyBox** is exactly that: one static executable containing a shell and hundreds of small commands. Check that Ubuntu's `busybox-static` really is static:

```console verify=output
$ file -b /usr/bin/busybox | grep -o 'statically linked'
statically linked
```

Here is the plan, as a layout:

```text
root/
├── init            a script: mounts the pseudo-filesystems, prints a message, starts a shell
├── bin/busybox     the one static program
├── dev/console     a character device (major 5, minor 1) for init's input and output
├── dev/  proc/  sys/   empty mount points
```

One trap first, because it shapes the script. Why can't `/init` just call `mount` as its first line? Try it in a chroot that holds nothing but BusyBox, and trace what the shell does:

```console verify=output
$ cd $(mktemp -d)
$ mkdir -p root/bin
$ cp /usr/bin/busybox root/bin/busybox
$ sudo strace -f -e trace=execve -o trace.txt chroot root /bin/busybox sh -c 'mount -t proc proc /proc' 2>&1; grep -o 'execve("/proc/self/exe"' trace.txt
sh: mount: not found
execve("/proc/self/exe"
```

This BusyBox build is set up to run its applets without searching `PATH`, but to start one of the larger ones it **executes itself again** through `/proc/self/exe`, and `/proc` isn't mounted yet: `ENOENT`, and the shell falls back to a `PATH` search and gives up. Installing the symlinks first (`busybox --install -s`) gives `mount` a real path to run from, which is why the script below starts with it. (Mounting itself won't work in this container's chroot, whatever you do: `mount` needs `CAP_SYS_ADMIN`.)

Now the tree. This block starts a fresh scratch directory, and the commands after it work in that same directory:

```console verify=output
$ cd $(mktemp -d)
$ mkdir -p root/bin root/dev root/proc root/sys
$ cp /usr/bin/busybox root/bin/busybox
$ printf '%s\n' '#!/bin/busybox sh' '/bin/busybox --install -s /bin' 'mount -t proc proc /proc' 'mount -t sysfs sysfs /sys' 'mount -t devtmpfs devtmpfs /dev' 'echo Hello from the initramfs' 'exec sh' > root/init
$ chmod +x root/init
$ cat root/init
#!/bin/busybox sh
/bin/busybox --install -s /bin
mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev
echo Hello from the initramfs
exec sh
```

Every line of `init` earns its place:

- **`#!/bin/busybox sh`**: the shebang. The kernel runs `/init` like any program: it reads this line and executes `/bin/busybox` with the arguments `sh /init`. There is no `/bin/sh` yet, and no `/usr/bin/env`; only what's in the archive exists. The interpreter named here *must be in the archive*.
- **`/bin/busybox --install -s /bin`**: BusyBox decides what to be by the name it's called with. `--install -s` creates a **symlink** per applet (`/bin/mount`, `/bin/sh`, `/bin/ls`…) in the directory you give. Without the links, bare command names aren't found. This one isn't optional, as the trap above showed.
- **`mount -t proc proc /proc`** and **`mount -t sysfs sysfs /sys`**: mount the pseudo-filesystems that expose processes and devices. They're empty mount points in the archive, and `/init` is the first thing that can fill them.
- **`mount -t devtmpfs devtmpfs /dev`**: a kernel-maintained `/dev` with the device nodes of every device the kernel has found.
- **`exec sh`**: replace the script with an interactive shell, so process 1 never exits. If PID 1 exits, the kernel panics. A real `/init` would instead mount the root and `exec switch_root /newroot /sbin/init` here.

Next, the device node. The kernel gives `/init` its standard input and output by opening `/dev/console`, so an initramfs needs that node in the archive itself; devtmpfs isn't mounted yet when `/init` starts. The kernel documentation's own example specification creates one. You make it with `mknod`, which needs root:

```bash
sudo mknod root/dev/console c 5 1
```

`c` means character device, `5 1` are its major and minor numbers (the console).

Finally, pack it. Run the packing command from inside the tree, so that names in the archive are relative:

```bash
cd root
find . | cpio -o -H newc -R 0:0 | gzip -9 > ../initramfs.cpio.gz
```

The complete result can be inspected without a reboot. This block rebuilds the tree in a few lines and packs it:

```console verify=output
$ cd $(mktemp -d)
$ mkdir -p root/bin root/dev root/proc root/sys
$ cp /usr/bin/busybox root/bin/busybox
$ printf '%s\n' '#!/bin/busybox sh' 'exec /bin/busybox sh' > root/init
$ chmod +x root/init
$ (cd root && find . | cpio -o -H newc -R 0:0 2>/dev/null | gzip -9 > ../initramfs.cpio.gz)
$ lsinitramfs initramfs.cpio.gz | sort
.
bin
bin/busybox
dev
init
proc
sys
$ zcat initramfs.cpio.gz | head -c 6; echo
070701
```

`070701` is the newc magic number at the very start of the archive. (`dev/console` is missing from this scratch tree because it needs `sudo mknod`; the exercise below asks for it.)

> [!LIMITATION]
> You can't boot your initramfs here: the container has no hypervisor of its own, so there's no QEMU, and the kernel is the VM's, started long ago. On a machine with QEMU, you'd boot it next to a kernel of the same architecture as the BusyBox you copied, with a line like `qemu-system-<arch> -kernel <kernel image> -initrd initramfs.cpio.gz -append "console=ttyS0 rdinit=/init" -nographic` plus the machine options your architecture needs. `rdinit=/init` is the default and shown only to name the parameter. The exercise checks the archive's structure instead.

::exercise[build-initramfs]

## What you learned

- The kernel mounts rootfs (RAM), unpacks the initramfs (a `newc` cpio archive, usually compressed, possibly with an uncompressed early archive glued in front) into it and runs `/init` as process 1; `rdinit=` overrides the name.
- Distributions need one because the drivers and tools needed to reach the root filesystem (storage modules, LVM, RAID, encryption, network) live on that filesystem. `/init` mounts the real root and hands over with `switch_root` or `run-init`.
- Ubuntu builds images with `mkinitramfs`/`update-initramfs` from hooks (build time) and boot scripts (run time), and you can inspect them with `lsinitramfs` and `unmkinitramfs`; `break=` stops the boot inside the initramfs.
- A minimal initramfs is a static BusyBox, an executable `/init` script whose interpreter exists inside the archive, empty `dev`, `proc` and `sys`, and a `dev/console` node; pack it with `find . | cpio -o -H newc -R 0:0 | gzip`.
- BusyBox needs its applet symlinks (`busybox --install -s /bin`) before bare `mount` works, because without `/proc` it can't re-run itself.
