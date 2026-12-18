# Partitions

Before a disk can hold a filesystem, it's usually divided into **partitions**: separate regions for the operating system, for data, for swap or for the firmware's boot files. The division is recorded in a **partition table** at the start of the disk. In this lesson you'll create and read partition tables in both formats Linux meets in practice, MBR and GPT, using `sfdisk`, `fdisk` and `parted`.

> [!LIMITATION]
> There are no real disks to spare here, and no loop devices. You'll work on **image files** in `~/lessons/partitions` instead. Partitioning tools treat a file just like a disk: the bytes they write are exactly what they'd write to `/dev/sdb`. The only difference is that the kernel never creates partition devices such as `disk.img1` for a file.

## Making a blank disk

A disk image is just a file of the right size. `truncate` makes one instantly, as a sparse file that uses no space until something is written into it:

```bash
cd ~/lessons/partitions
truncate -s 64M demo.img
```

Disks are addressed in **sectors**, traditionally 512 bytes each, numbered from 0. This addressing is called **LBA**, *logical block addressing*. A 64 MiB image has 131,072 sectors.

## MBR: the classic table

The **MBR** (*Master Boot Record*) format dates from the IBM PC. Everything lives in sector 0: 446 bytes of boot code, a table of **four** 16-byte partition entries, and the two-byte signature `55 AA`. Each entry stores a start and a length as 32-bit sector numbers and a one-byte **type** code. That design sets MBR's limits:

- At most **four primary partitions**. To get more, one of them can be an **extended** partition, a container that holds **logical** partitions, numbered from 5 upwards.
- At most **2 TiB** addressable: 2³² sectors of 512 bytes. On a bigger disk, `sfdisk` warns that the DOS format can't be used and suggests GPT, and anything past 2 TiB stays unusable.
- Common type codes are `83` Linux, `82` Linux swap, `8e` Linux LVM, `ef` EFI System, `05` extended, and `ee` GPT protective.

Tools call an MBR table a **dos** label. Here's one made with `sfdisk`, which reads a description of the table from its standard input:

```console verify=output
$ cd ~/lessons/partitions
$ truncate -s 64M mbr.img
$ printf 'label: dos\nlabel-id: 0x5ca1ab1e\nsize=16MiB, type=L, bootable\nsize=16MiB, type=S\ntype=L\n' | sfdisk -q mbr.img
$ fdisk -l mbr.img
Disk mbr.img: 64 MiB, 67108864 bytes, 131072 sectors
Units: sectors of 1 * 512 = 512 bytes
Sector size (logical/physical): 512 bytes / 512 bytes
I/O size (minimum/optimal): 512 bytes / 512 bytes
Disklabel type: dos
Disk identifier: 0x5ca1ab1e

Device     Boot Start    End Sectors Size Id Type
mbr.img1   *     2048  34815   32768  16M 83 Linux
mbr.img2        34816  67583   32768  16M 82 Linux swap / Solaris
mbr.img3        67584 131071   63488  31M 83 Linux
$ rm mbr.img
```

Each line of the script describes one thing:

- `label: dos` asks for an MBR table. `label-id` sets the 32-bit **disk identifier**; leave it out and `sfdisk` picks a random one.
- Each partition line lists named fields. `size=16MiB` is a size in bytes with a binary suffix; a plain number would be sectors. With no `start=`, each partition starts at the next free, aligned sector, and with no `size=`, it takes all the remaining space.
- `type=L` and `type=S` are shortcuts for Linux and Linux swap. `sfdisk` also understands `U` (EFI System), `V` (LVM), `R` (RAID) and `Ex` (extended), or a raw code such as `type=83`.
- `bootable` sets the *active* flag that old BIOS boot code looks for. Linux itself ignores it.

`-q` keeps `sfdisk` quiet; without it, it describes the old and new tables as it works. `fdisk -l` (*list*) then prints the table. Note `Start 2048`: the first partition begins 1 MiB into the disk, not at sector 1.

## GPT: the modern table

**GPT**, the *GUID Partition Table*, is part of the UEFI specification, and it's what every current installer uses. Its layout, with 512-byte sectors:

| Sector | Contents |
|---|---|
| 0 | A **protective MBR**: one MBR entry of type `ee` covering the whole disk, so old MBR-only tools see the disk as full rather than empty. |
| 1 | The **GPT header**, starting with the signature `EFI PART`. It records the disk's GUID, the usable sector range and CRC32 checksums of itself and of the entry array. |
| 2–33 | The **partition entry array**: by default 128 entries of 128 bytes each. |
| … | The partitions. |
| last 33 | A **backup** entry array and, in the very last sector, a backup header. |

Because sector numbers are 64-bit, GPT has no practical size limit, and there are no primary, extended or logical partitions: just up to 128 equal entries. Each entry holds a **type GUID** (what the partition is for), a **unique GUID** (its `PARTUUID`), a **name** of up to 36 characters (its `PARTLABEL`), and attribute flags. And because there's a backup copy at the end of the disk, a damaged header can be repaired.

```console verify=output
$ cd ~/lessons/partitions
$ truncate -s 64M gpt.img
$ printf 'label: gpt\nsize=16MiB, type=U, name=esp\nsize=32MiB, type=L, name=root\ntype=S, name=swap\n' | sfdisk -q gpt.img
$ partx -s -o NR,START,END,SECTORS,SIZE,NAME gpt.img
NR  START    END SECTORS SIZE NAME
 1   2048  34815   32768  16M esp
 2  34816 100351   65536  32M root
 3 100352 129023   28672  14M swap
$ dd if=gpt.img bs=1 skip=512 count=8 status=none; echo
EFI PART
$ fdisk -l -t dos gpt.img | tail -n 2
Device     Boot Start    End Sectors Size Id Type
gpt.img1            1 131071  131071  64M ee GPT
$ rm gpt.img
```

`partx -s` shows the partitions in a file or on a disk, with the columns you choose. The `dd` command reads the 8 bytes at offset 512 (`bs=1 skip=512 count=8`), the start of sector 1, and finds the header's signature; `status=none` stops `dd` printing its transfer statistics. `fdisk -t dos` forces `fdisk` to read the disk as MBR, and it shows the protective entry: type `ee`, from sector 1 to the end.

Notice where the swap partition ends: sector 129,023, not the last usable sector, 131,038. `sfdisk` rounds partition sizes down to whole MiB, so the last 2015 sectors stay free.

### Partition type GUIDs

GPT types are GUIDs, so tools show both the GUID and a friendly name. The ones you'll meet most:

| Name | `sfdisk` shortcut | Type GUID |
|---|---|---|
| EFI System | `U` | `C12A7328-F81F-11D2-BA4B-00A0C93EC93B` |
| Linux filesystem | `L` | `0FC63DAF-8483-4772-8E79-3D69D8477DE4` |
| Linux swap | `S` | `0657FD6D-A4AB-43C4-84E5-0933C84B4F4F` |
| Linux LVM | `V` | `E6D6D379-F507-44C2-A23C-238F2A3DF928` |
| Linux RAID | `R` | `A19D880F-05FC-4D3B-A006-743F0F84911E` |

`sfdisk --list-types --label gpt` lists them all. The type doesn't decide what's inside a partition, which is up to `mkfs`, but installers, boot firmware and `systemd` read it to find the EFI System partition, swap and so on. The **EFI System Partition** (ESP) is a small FAT partition holding boot loaders, which UEFI firmware reads at power-on.

### Which one to use?

Use GPT unless something forces MBR: an old BIOS-only machine that must boot from the disk, or a device that only understands MBR. GPT is required above 2 TiB and for UEFI booting.

::exercise[gpt-layout]

## Alignment

Every partition above starts on a multiple of 2048 sectors, that is, 1 MiB. That's deliberate. Modern disks have 4 KiB physical sectors even when they present 512-byte logical ones, SSDs erase flash in much larger blocks, and RAID arrays write in stripes. A partition that starts in the middle of one of those units makes every filesystem block straddle two of them, and each write turns into a slow read-modify-write. A 1 MiB boundary is a multiple of all common unit sizes, so `fdisk`, `sfdisk` and `parted` all align to it by default. `sfdisk` calls this the **grain**.

Once a disk has partitions, `parted` can check one against the alignment the device asks for. Try it on `demo.img` after the `parted` example below:

```bash
parted demo.img align-check optimal 1
```

It answers `1 aligned`, or for example `1 not aligned: 2049s % 2048s != 0s` when partition 1 starts one sector too late.

When you partition with `parted`, give sizes in `MiB` or as percentages, and it aligns for you.

## Three tools for the same job

### sfdisk: scriptable

`sfdisk` is made for scripts, as you saw. Its most useful tricks:

| Command | Effect |
|---|---|
| `sfdisk -d disk > table.txt` | **Dump** the table in its own input format: a backup. |
| `sfdisk disk < table.txt` | Write a table from a script or a dump. |
| `sfdisk -l disk` | List the table, like `fdisk -l`. |
| `sfdisk -J disk` | Print the table as JSON, handy with `jq`. |
| `sfdisk --part-type disk 2 swap` | Change partition 2's type. |
| `sfdisk --part-label disk 2 data` | Rename a GPT partition. |
| `sfdisk -V disk` | Verify the table for errors. |

A dump looks like this. Each partition line carries its exact start, size and type, so restoring a dump onto another disk of the same size reproduces the layout sector for sector:

```text
label: dos
label-id: 0x5ca1ab1e
device: mbr.img
unit: sectors
sector-size: 512

mbr.img1 : start=        2048, size=       32768, type=83, bootable
mbr.img2 : start=       34816, size=       32768, type=82
mbr.img3 : start=       67584, size=       63488, type=83
```

Keep a dump of every important disk's table. If someone overwrites it by accident, `sfdisk disk < table.txt` puts it back, and the filesystems inside are untouched, because a partition table only describes where partitions are.

::exercise[clone-table]

### fdisk: interactive

`fdisk disk.img` opens an interactive session. Nothing is written until you say so, which makes it the friendliest tool for one-off changes. The single-letter commands:

| Key | Action |
|---|---|
| `m` | Help |
| `p` | Print the table |
| `g` / `o` | Create a new, empty GPT / DOS table |
| `n` | New partition (it asks for the number, first sector and last sector; type `+16M` for a size) |
| `t` | Change a partition's type (`L` lists the types) |
| `d` | Delete a partition |
| `w` | Write the table and quit |
| `q` | Quit **without** saving |

### parted: GNU's partition editor

`parted` can work interactively too, but with `-s` (*script*) it takes the whole job as arguments. `mklabel` creates a table (`gpt` or `msdos`), and `mkpart` takes a name, a filesystem-type hint and the start and end:

```bash
parted -s demo.img mklabel gpt mkpart esp fat32 1MiB 17MiB set 1 esp on mkpart data ext4 17MiB 100%
parted -s demo.img unit MiB print
```

The filesystem type in `mkpart` only chooses a suitable partition type; it doesn't create a filesystem. `set 1 esp on` marks partition 1 as an EFI System partition. Unlike `fdisk`, `parted` has no separate write step: each command changes the disk as soon as it runs.

> [!WARNING]
> On a real disk, all three tools change the table the moment you write it, and a wrong device name destroys data. Always check with `lsblk` which disk you're about to change. In this container you'll see messages such as *systemd-udevd is not running* from `parted`: it asks udev to refresh device nodes after a change, which doesn't apply to image files.

## What you learned

- MBR keeps four 16-byte entries in sector 0, so it allows four primary partitions (or an extended one with logical partitions inside) and disks up to 2 TiB.
- GPT has a protective MBR, a header with the signature `EFI PART`, 128 entries with type GUIDs, unique GUIDs and names, and a backup copy at the end of the disk.
- Partitions start on 1 MiB boundaries so that they align with physical sectors, flash blocks and RAID stripes.
- `sfdisk` scripts and dumps tables (`-d`, `-J`, `--part-type`), `fdisk` edits them interactively, and `parted -s` edits them from the command line, writing immediately.
