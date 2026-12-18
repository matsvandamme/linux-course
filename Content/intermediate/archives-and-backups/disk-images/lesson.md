# Disk images and verified restores

tar and rsync copy **files**. Sometimes you need to copy what lies underneath them: a whole disk or partition, byte for byte, including the file system's own structures, boot code and free space. The result is a **disk image**, a single file that holds a disk. This lesson covers the classic tool for that, `dd`, the image files it works with, and the habit that separates real backups from hopeful ones: proving that a restore works.

## dd: copy blocks

`dd` copies data from an input to an output, a block at a time. Its arguments look unlike any other command, as `name=value` operands:

| Operand | Meaning |
|---|---|
| `if=FILE` | input file (default: standard input) |
| `of=FILE` | output file (default: standard output) |
| `bs=BYTES` | read and write this many bytes at a time (default: 512) |
| `count=N` | copy only N input blocks |
| `skip=N` | skip N blocks of the input first |
| `seek=N` | skip N blocks of the output first |
| `status=LEVEL` | `none` for silence, `progress` for a running report |
| `conv=…` | conversions, such as `notrunc`, `sparse` or `fsync` |

Sizes take suffixes: `K`, `M` and `G` are powers of 1024, while `kB`, `MB` and `GB` are powers of 1000. When it's done, dd reports on standard error how many blocks it read and wrote:

```console verify=output
$ cd ~/lessons/disk-images/demo
$ dd if=/dev/zero of=zeros.img bs=1M count=16 2>&1 | grep records
16+0 records in
16+0 records out
$ stat -c '%s %n' zeros.img
16777216 zeros.img
$ seq 1 1000 | head -c 2500 > blob.bin
$ dd if=blob.bin of=blob-copy.bin bs=1000 2>&1 | grep records
2+1 records in
2+1 records out
$ cmp blob.bin blob-copy.bin && echo identical
identical
```

`/dev/zero` is an endless source of zero bytes, so `bs=1M count=16` made exactly 16 MiB. The notation `W+P` counts **W** whole blocks and **P** partial ones: the 2500-byte file gave two full 1000-byte blocks and one short block of 500. The third line of the report, filtered out here, gives the byte count, time and speed, which differ on every run.

### Choosing a block size

`bs` doesn't change *what* is copied, only how many bytes dd moves per read and write. The default of 512 bytes means millions of tiny system calls for a large disk, which is slow. A block size of a few megabytes, such as `bs=4M`, is a common choice for whole disks. `count` always counts blocks, so `bs=1M count=16` and `bs=4M count=4` both copy 16 MiB.

When the input is a pipe, a read can return fewer bytes than asked for, and each short read still counts as a block. Add `iflag=fullblock` whenever you combine `count` with a pipe, so that every block is full.

## Writing into the middle: seek and conv=notrunc

`seek=N` starts writing N output blocks into the output. dd normally **truncates** the output file first, which is fine for a new copy but destroys an image you only wanted to patch. `conv=notrunc` keeps the rest of the file:

```console verify=output
$ cd ~/lessons/disk-images/demo
$ printf 'BOOT' > tag.bin
$ cp zeros.img a.img
$ cp zeros.img b.img
$ dd if=tag.bin of=a.img bs=1 seek=512 status=none
$ dd if=tag.bin of=b.img bs=1 seek=512 conv=notrunc status=none
$ stat -c '%s %n' a.img b.img
516 a.img
16777216 b.img
$ dd if=b.img bs=1 skip=512 count=4 status=none; echo
BOOT
```

`a.img` was cut off right after the four new bytes. `b.img` kept its full 16 MiB, with `BOOT` at offset 512. The last command used `skip` to read those four bytes back. Without `of=`, dd writes to standard output, and `echo` only added a newline.

::exercise[patch-firmware]

## The disk destroyer

dd does exactly what it's told, without a single question. Swap `if` and `of`, or type `sdb` where you meant `sdc`, and it overwrites the disk you wanted to save, from the very first block, partition table included. That's why people joke that dd stands for *disk destroyer*. Real disks appear as device files such as `/dev/sda` or `/dev/nvme0n1`, and these habits keep them safe:

- **Identify the device first.** `lsblk` lists disks with their sizes and mount points, and `/dev/disk/by-id/` has names that include the model and serial number. Check the size matches the disk you think it is.
- **Read before you write.** Copying *from* a disk into an image file is harmless, while writing *to* a device is the dangerous direction. Pause before every `of=/dev/…` and read the command again.
- **Unmount first.** Never image or overwrite a disk whose file systems are mounted and in use.
- **Watch and flush.** `status=progress` shows how far a long copy has got, and `conv=fsync` makes dd write everything to the device before it exits, so it's safe to unplug afterwards.

```bash
lsblk
sudo dd if=/dev/sdX of=disk.img bs=4M status=progress
```

The second line is the shape of a real disk backup, with `/dev/sdX` standing for the disk you identified. Don't run it here.

> [!LIMITATION]
> This container has no real disks to practise on. `lsblk` lists the Linux VM's disks, but there are no device files for them in `/dev`, and there are no loop devices, so image files can't be mounted either. Everything in this lesson uses ordinary image files, which dd treats exactly like disks.

## Sparse files

An image of a mostly empty disk is mostly zeros. Linux file systems can store such a file **sparsely**: ranges that were never written are recorded as *holes* and take no space, yet read back as zeros. `truncate -s SIZE` sets a file's length, creating it if needed, and any extension is a hole:

```console verify=output
$ cd ~/lessons/disk-images/demo
$ truncate -s 1G sparse.img
$ stat -c '%s bytes, %b blocks allocated: %n' sparse.img
1073741824 bytes, 0 blocks allocated: sparse.img
$ du -h zeros.img sparse.img
16M	zeros.img
0	sparse.img
$ du -h --apparent-size sparse.img
1.0G	sparse.img
```

The file is 1 GiB long, but **no blocks** are allocated. `ls -l` and `du --apparent-size` report the length, while plain `du` reports the space really used. When the two differ a lot, you're looking at a sparse file. `truncate -s +100M` extends a file and `truncate -s -100M` shrinks it, throwing data away.

The zeros dd wrote into `zeros.img` really occupy 16 MiB. `conv=sparse` makes dd seek over all-zero blocks instead of writing them:

```console verify=output
$ cd ~/lessons/disk-images/demo
$ dd if=zeros.img of=zeros-sparse.img bs=1M conv=sparse status=none
$ du -h zeros-sparse.img
0	zeros-sparse.img
$ cmp zeros.img zeros-sparse.img && echo identical
identical
```

Copies can lose the holes, so tell your tools about them. `cp` detects sparse files by default, and `--sparse=always` makes holes from any long run of zeros. `tar -S` (`--sparse`) and `rsync -S` (`--sparse`) handle them too. Without them, backing up a 1 GiB sparse image can write a full gigabyte of zeros.

::exercise[sparse-disk]

## A file system in a file

An image file can hold a real file system. `mkfs.ext4` formats a regular file just as it would format a partition:

```console verify=output
$ cd ~/lessons/disk-images/demo
$ rm -f fs.img
$ truncate -s 32M fs.img
$ mkfs.ext4 -q fs.img
$ file -b fs.img | cut -d, -f1
Linux rev 1.0 ext4 filesystem data
```

`-q` keeps mkfs quiet. On a normal system you'd mount the image with `sudo mount -o loop fs.img /mnt` to use the files inside. That needs a loop device, which this container doesn't have, but the image itself is real: `debugfs -R 'ls -l' fs.img` lists its root folder without mounting it.

## Checksums: proving two copies are the same

A checksum such as **SHA-256** condenses any amount of data into 64 hexadecimal digits. Change a single bit, and the checksum changes completely. That makes it the tool for answering "is this copy identical to the original?" without needing the original next to it:

```console verify=output exit=1
$ cd ~/lessons/disk-images/demo
$ sha256sum zeros.img
080acf35a507ac9849cfcba47dc2ad83e01b75663a516279c8b9d243b719643e  zeros.img
$ sha256sum zeros.img blob.bin > SHA256SUMS
$ sha256sum -c SHA256SUMS
zeros.img: OK
blob.bin: OK
$ printf 'X' | dd of=blob.bin bs=1 seek=100 conv=notrunc status=none
$ sha256sum -c SHA256SUMS
zeros.img: OK
blob.bin: FAILED
sha256sum: WARNING: 1 computed checksum did NOT match
```

Each line of a checksum file is the checksum, two spaces and the file name. `-c` (`--check`) reads such a file, recomputes every checksum and reports `OK` or `FAILED`, and its exit status is non-zero if anything failed, which is why this block ends with status 1. One changed byte was enough. 16 MiB of zeros always has the checksum shown above, on every computer. That's the point: you can store checksums away from the data and check the data anywhere, later.

## A backup you haven't restored isn't a backup

Backups fail quietly. A disk fills up, a script stops running, a file is cut short in transit, and nobody notices until the day it's needed. The only proof that a backup works is a **restore**: unpack it somewhere harmless and check the result against a checksum taken from the original. Here's the whole cycle with the file system image:

```console verify=output
$ cd ~/lessons/disk-images/demo
$ sha256sum fs.img > fs.img.sha256
$ gzip -c fs.img > fs.img.gz
$ gzip -t fs.img.gz && echo "archive intact"
archive intact
$ mkdir -p restore-test
$ gunzip -c fs.img.gz > restore-test/fs.img
$ cd restore-test && sha256sum -c ../fs.img.sha256
fs.img: OK
```

`gzip -t` showed the backup file wasn't damaged. Restoring into a separate folder left the original untouched, and the checksum, taken *before* the backup, showed that what came back is identical, bit for bit.

### The 3-2-1 rule

A verified backup still has to survive whatever destroys the original. CISA, the US cybersecurity agency, recommends the **3-2-1 rule**:

- **3** copies of important data: the original and two backups;
- on **2** different types of storage media, such as a local disk and the cloud;
- with **1** copy off-site, away from the building where the original lives.

A second disk in the same machine protects against one disk failing, but not against a fire, a theft, or ransomware that encrypts everything it can reach. CISA also recommends scheduled recovery tests, which is what you just did, and what the last exercise asks for.

::exercise[verified-restore]

## What you learned

- `dd` copies blocks with `if`, `of`, `bs` and `count`. `seek` and `skip` move within the output and input, and `conv=notrunc` patches a file without cutting it off.
- dd never asks for confirmation. Identify devices with `lsblk`, read before you write, and treat every `of=/dev/…` with suspicion.
- `truncate -s` makes sparse files: `ls -l` shows their length and `du` the space really used. Use `conv=sparse`, `cp --sparse`, `tar -S` or `rsync -S` to keep the holes.
- `sha256sum` and `sha256sum -c` prove that a copy is identical to the original.
- Test every backup by restoring it and comparing checksums, and keep 3 copies on 2 kinds of media with 1 off-site.
