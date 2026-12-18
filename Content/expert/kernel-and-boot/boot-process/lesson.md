# How Linux boots

Between pressing the power button and seeing a login prompt, a computer runs a relay race of five or six programs, each of which exists only to find and start the next one. When a machine won't boot, the first question is always "which runner dropped the baton?". This lesson walks the whole chain, shows the real configuration syntax of the boot loader, and is honest about what this container can show: very little of the early stages, but enough to read the baton the kernel was handed.

## The chain

```text
firmware  ->  boot loader  ->  kernel  ->  initramfs  ->  switch root  ->  systemd  ->  default target
 (UEFI)        (GRUB)         (+ command    (/init,         (real root      (PID 1)      (multi-user,
                               line)         early           takes over)                  graphical)
                                             userspace)
```

The `bootup(7)` manual page summarises it in one paragraph: "Firmware performs basic hardware setup and passes control to a boot loader, which loads the kernel. The kernel then mounts an initramfs, which finds the root file system. The initrd hands off to the system manager on the real root, which probes remaining hardware, mounts file systems, and starts services." Each step in turn:

### 1. Firmware: UEFI or BIOS

The first code to run is stored on the motherboard. On a modern PC or an Arm server it's **UEFI**; older PCs use the legacy **BIOS**. The firmware initialises the CPU, memory and basic devices, then has to find something to hand over to:

- **UEFI** keeps a list of boot entries in non-volatile memory (you can see them with `efibootmgr` on a real machine). Each entry points to an *EFI application* (a program, not a disk sector) in a small FAT-formatted partition called the **EFI System Partition (ESP)**, normally mounted at `/boot/efi`. If no entry exists, as on a USB stick, the firmware falls back to a default file name in the ESP, `\EFI\BOOT\BOOT` plus an architecture name: `BOOTX64.EFI` on x86-64, `BOOTAA64.EFI` on 64-bit Arm. The specification of all this is the UEFI standard, section 3 (*Boot Manager*).
- **Legacy BIOS** loads the first 512-byte sector of the boot disk, the master boot record, and runs the tiny program in it, which then loads the rest of the boot loader.

A Linux system can tell you how it booted. A directory `/sys/firmware/efi` exists only on a machine that booted through UEFI:

```bash
[ -d /sys/firmware/efi ] && echo UEFI || echo "BIOS (or no firmware information visible)"
```

### 2. The boot loader

The boot loader's jobs: show a menu if asked, load the **kernel image** and an **initramfs** from the disk into memory, hand the kernel its **command line**, and jump to the kernel. The Linux kernel's `bootparam(7)` notes that when the BIOS boots a kernel directly, "you have no opportunity to specify any parameters", so a boot loader "that is able to pass parameters, such as GRUB" is what makes the command line possible.

- **GRUB 2** is the default on Ubuntu and many other distributions.
- **systemd-boot** is a smaller UEFI-only loader.
- Embedded and Arm boards often use U-Boot. Virtual machines can also skip the boot loader: the hypervisor loads the kernel itself.

On Ubuntu, `/boot` holds what the loader needs: the kernel (`vmlinuz-<release>`), its initramfs (`initrd.img-<release>`) and GRUB's own files in `/boot/grub`.

### 3. The kernel

The kernel starts, parses its command line, sets up memory and the CPUs, initialises the drivers that are built into it and **mounts an in-memory root filesystem**. It unpacks the initramfs into it and runs `/init` from there. The next lesson in this module is entirely about that.

### 4. Early user space: the initramfs

The initramfs is a small first root filesystem, delivered with the kernel, containing just enough programs to find the *real* root: load the disk driver, assemble RAID or LVM volumes, ask for the disk-encryption password, locate the root partition by UUID. The kernel can't be expected to know all of that itself, which is why distributions put it in a separate, replaceable archive.

### 5. Switching root and starting PID 1

When the real root filesystem is mounted, the initramfs's last act is to move to it and `exec` the **real init**, using a tool such as `switch_root` (BusyBox) or `run-init` (Ubuntu's klibc). The initramfs files are discarded, and the new program becomes **process 1**, which on Ubuntu is **systemd**.

### 6. systemd and its targets

systemd starts everything else, in parallel, guided by dependencies (see *Targets and dependencies* in the systemd module). `bootup(7)` shows the main waypoints: `sysinit.target` (early setup such as mounting file systems and loading kernel parameter files with sysctl), `basic.target`, then `multi-user.target` and `graphical.target`. The target that boot aims for is `default.target`, "usually … simply an alias of `graphical.target` or `multi-user.target`". Inside the initramfs, systemd-based initrds also run systemd, up to `initrd.target`, and detect that situation by the file `/etc/initrd-release`.

::exercise[boot-order]

## What you can see from inside this container

Almost all of that is invisible here. The container only starts at step 6, in a way: its processes run on a kernel that was booted long before, by a virtual machine you didn't start from a boot menu. What's left:

```console verify=output exit=1
$ dmesg
dmesg: read kernel buffer failed: Operation not permitted
```

Even the kernel's boot log, the message buffer that `dmesg` prints, is off limits: the kernel restricts it (`dmesg_restrict`), and reading it needs a capability the container doesn't have.

```console verify=output
$ ls -A /boot | wc -l
0
$ ls -A /sys/firmware | wc -l
0
```

`/boot` is empty (an Ubuntu container image has no kernel to put there), and `/sys/firmware`, where UEFI and ACPI tables appear on a real machine, is masked by the container runtime. Process 1 is `tini`, not systemd, as you saw in the system-tour module. What you can read is what the *VM's* kernel was given:

```bash
cat /proc/uptime
cat /proc/cmdline
```

The first number in `/proc/uptime` is the kernel's uptime in seconds, which is the VM's, not the container's. The second is the time spent in the idle process (`proc_uptime(5)`). And `/proc/cmdline` is the **kernel command line** the boot loader (or here, the hypervisor) passed in, in one line.

## The kernel command line

Everything on that line is a word separated by spaces. The kernel's own documentation says how they're sorted: the kernel handles the parameters it knows. A parameter it doesn't know *and* that contains no dot goes to `init`: "parameters with '=' go into init's environment, others are passed as command line arguments to init". Parameters with a dot belong to a driver or a program (`eth0.dhcp`, `systemd.unit=…`, `virtio_net.disable_csum=1`: the part before the dot names the module). Everything after a lone `--` is passed to init as arguments. Dashes and underscores are interchangeable in parameter names. You'll meet these most often:

| Parameter | Meaning |
|---|---|
| `root=` | The root filesystem. A device (`/dev/vda2`), or on Ubuntu `UUID=…` that the initramfs resolves. |
| `rootfstype=` | The filesystem type of the root, such as `ext4`. |
| `ro`, `rw` | Mount the root filesystem read-only or read-write at first. Normal boots start read-only, so the file system can be checked; init remounts it read-write. |
| `init=` | Run this program instead of `/sbin/init`. The kernel tries `/sbin/init`, `/etc/init`, `/bin/init`, `/bin/sh` in turn if it isn't set. |
| `rdinit=` | Run this program instead of `/init` from the initramfs. |
| `quiet` | Suppress most boot messages. |
| `console=` | Where kernel messages go (`console=tty0`, `console=ttyS0,115200` for a serial port). |
| `loglevel=` | How severe a kernel message has to be to appear on the console. |
| `systemd.unit=` | Handled by systemd: boot into this unit instead of `default.target`. |

Look at the one in this VM. On the Docker Desktop that this lesson was written on, it started with `init=/initd`, `root=/dev/vdb rootfstype=erofs ro` and `console=hvc0`, followed by parameters for Docker's own networking and the VM's id. The contents depend on your Docker Desktop's version and settings, so read your own. Two points to notice: the VM's init isn't `/sbin/init` but a program of Docker's (`init=/initd`), and the line has no `BOOT_IMAGE=`, the word GRUB adds to the command lines it builds. Both fit a hypervisor that loads the kernel directly.

::exercise[read-cmdline]

## GRUB's configuration

On Ubuntu you don't write the boot menu by hand. You set options in **`/etc/default/grub`**, and a script generates the real configuration from it. The GRUB manual says: "The file `/etc/default/grub` controls the operation of `grub-mkconfig`. It is sourced by a shell script, and so must be valid POSIX shell input; normally, it will just be a sequence of `KEY=value` lines, but if the value contains spaces or other special characters then it must be quoted."

These are the variables you'll touch (from the manual's list of valid keys):

| Variable | Meaning |
|---|---|
| `GRUB_DEFAULT` | The menu entry to boot by default; `0` is the first. |
| `GRUB_TIMEOUT` | Seconds before the default entry boots. `0` boots at once, `-1` waits for ever. The default is 5. |
| `GRUB_TIMEOUT_STYLE` | `menu` shows the menu, then waits. With `countdown` or `hidden`, GRUB waits for `GRUB_TIMEOUT` *before* showing a menu, and a key press (Esc, F4 or Shift) opens it. |
| `GRUB_CMDLINE_LINUX` | Kernel command-line words for **every** Linux entry. |
| `GRUB_CMDLINE_LINUX_DEFAULT` | Extra words only for the normal entry, not for the recovery entry. |
| `GRUB_DISABLE_RECOVERY` | If `true`, don't generate recovery entries. |

A file in that style, modelled on the one Debian ships (comment lines start with `#`):

```text
# If you change this file, run 'update-grub' afterwards to update /boot/grub/grub.cfg.
GRUB_DEFAULT=0
GRUB_TIMEOUT_STYLE=hidden
GRUB_TIMEOUT=0
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
GRUB_CMDLINE_LINUX=""
```

After editing, run **`sudo update-grub`**: on Debian and Ubuntu it's the wrapper that runs `grub-mkconfig` and writes `/boot/grub/grub.cfg`. That file is generated, so never edit it by hand; your changes would vanish at the next kernel update. What it contains, per kernel, is a `menuentry` made of GRUB's own commands. The two that matter are `linux`, which loads the kernel and passes "the rest of the line … as the kernel command-line", and `initrd`, which loads the initramfs after it. A simplified entry, with the device and file names invented for illustration:

```text
menuentry 'Ubuntu' --class ubuntu --class gnu-linux {
    search --set=root --fs-uuid 0123abcd-0000-4000-8000-000000000001
    linux  /boot/vmlinuz-6.8.0-45-generic root=UUID=0123abcd-0000-4000-8000-000000000001 ro quiet splash
    initrd /boot/initrd.img-6.8.0-45-generic
}
```

You can also change a single boot without editing any file. At the GRUB menu, press **`e`** to edit the selected entry, change the `linux` line, and press Ctrl-x or F10 to boot it. The edit lasts for that one boot. (Pressing `c` opens a bare GRUB command line.)

> [!LIMITATION]
> There's no GRUB in this container: no `/boot`, no `/etc/default/grub`, and `update-grub` isn't installed. The exercise below uses a copy of such a file in your lesson folder, so you can practise the syntax; run the real thing on a spare Ubuntu machine or VM.

::exercise[grub-default]

## Recovery basics

When a system won't boot, you change the command line for one boot (with `e` in GRUB) to skip the part that's broken:

- **`systemd.unit=rescue.target`** (or the words `rescue`, `single`, `1`) boots into a small system with a root shell. `systemd.unit=emergency.target` (or `emergency`) is the most minimal way in: according to `systemd.special(7)` it "does not pull in other services or mounts", so usually only PID 1 and a shell run. `rescue.target` also starts the most basic services and mounts all file systems. The systemd manual defines these: `systemd.unit=` "overrides the unit to activate on boot. Defaults to `default.target`".
- **`init=/bin/sh`** replaces systemd with a shell, so you land at a prompt with the real root already mounted (usually read-only: `mount -o remount,rw /` first). `rdinit=/bin/sh` does the same one stage earlier, in the initramfs; the kernel documentation calls it "the initramfs equivalent of `init=/bin/sh`".
- **`break=premount`** (Ubuntu's initramfs-tools) stops in the initramfs, before the root filesystem is mounted. Possible phases: `top`, `modules`, `premount`, `mount`, `mountroot`, `bottom` and `init`. The man page `initramfs-tools(7)` describes it as "spawns a shell in the initramfs image at the chosen phase". The Fedora/RHEL equivalent, from dracut, is `rd.break`.

The usual repair sequence is: boot the entry with one of these, fix whatever broke (a bad `/etc/fstab` line, a wrong parameter, a full disk), then `exec /sbin/init` or reboot.

> [!WARNING]
> Anyone who can edit the command line at the boot menu and get `init=/bin/sh` has a root shell. That's why physical access to a machine counts as root access, and why GRUB can be password-protected and disks encrypted.

## What you learned

- The boot chain is firmware (UEFI or BIOS), boot loader (GRUB), kernel with its command line, initramfs, switch root to the real init, systemd, and the default target.
- The kernel command line (`/proc/cmdline`) carries `root=`, `ro`/`rw`, `init=`, `quiet`, `console=` and, for systemd, `systemd.unit=`; unknown words go to init.
- On Ubuntu, edit `/etc/default/grub` (shell syntax, keys such as `GRUB_TIMEOUT` and `GRUB_CMDLINE_LINUX_DEFAULT`) and run `update-grub`, which generates `grub.cfg` with its `linux` and `initrd` lines.
- For recovery, edit the entry at the menu: `systemd.unit=rescue.target`, `init=/bin/sh` or `break=premount`.
- This container shows none of the early stages: `dmesg` is blocked, `/boot` and `/sys/firmware` are empty, and the VM starts the kernel without GRUB, but `/proc/cmdline` and `/proc/uptime` are the VM's own.
