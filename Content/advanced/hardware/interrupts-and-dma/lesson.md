# Interrupts, DMA and I/O

A disk takes milliseconds to answer; a CPU executes millions of instructions in that time. If the CPU had to keep asking "are you done yet?", it would waste most of its life waiting. Hardware solves this with three mechanisms that every driver relies on: **interrupts** to get the CPU's attention, **DMA** to move data without the CPU, and **memory-mapped I/O** to talk to the device in the first place. In this lesson you'll see all three in the VM that runs this course.

## Interrupts: the device taps the CPU on the shoulder

The alternative to interrupts is **polling**: the driver reads a status register over and over until the device is ready. That's simple, but it burns CPU time and adds delay.

With an **interrupt**, the CPU gets on with other work. When the device has something to report (a packet arrived, a disk read finished, a key was pressed), it raises a signal. The CPU stops what it's doing, saves its state and jumps to the kernel's interrupt code, which runs the **handler** the driver registered for that interrupt. The handler does the urgent minimum, such as acknowledging the device and noting what finished, and leaves the slower work for later. Then the interrupted program carries on, never knowing it was paused.

A few terms you'll meet in the files below:

- **IRQ** (*interrupt request*) number: the kernel gives every interrupt source a number. Drivers ask for one and the kernel calls their handler when it fires.
- **Interrupt controller**: the chip that collects device signals and delivers them to CPUs. Arm systems use a GIC (*Generic Interrupt Controller*); x86 PCs use APICs.
- **hwirq**: the number the controller itself uses for a line. The kernel maps it to its own Linux IRQ number, which "has no relationship to hardware interrupt numbers", as the kernel's irq-domain documentation puts it.
- **Level or edge triggered**: a *level* interrupt stays active as long as the line holds its active level; an *edge* interrupt is a single rising or falling transition, which the controller latches.
- **MSI** (*message signalled interrupts*): modern PCI Express devices don't use a wire at all. An MSI "is a write from the device to a special address which causes an interrupt to be received by the CPU."
- **IPI** (*inter-processor interrupt*): CPUs also interrupt each other, for example to ask another CPU to reschedule or to run a function.

## Counting interrupts

On a normal Linux system, `cat /proc/interrupts` prints a table with one row per IRQ, one column per CPU and the handler names. In this container it prints nothing at all. Look at what it really is:

```console verify=output
$ stat -c '%n: %F %Hr:%Lr' /proc/interrupts
/proc/interrupts: character special file 1:3
$ wc -c < /proc/interrupts
0
```

You know device 1:3 from the *Device files* lesson: Docker bind-mounts `/dev/null` over `/proc/interrupts`, one of several paths it masks in every container.

The same counters are available elsewhere. `/proc/stat` has an `intr` line. Its first number is the total of all interrupts serviced since boot, including some unnumbered architecture-specific ones; after that comes one counter per IRQ number, starting with IRQ 0:

```bash
grep ^intr /proc/stat
awk '/^intr/ { for (i = 3; i <= NF; i++) if ($i > 0) print "IRQ " i - 3 ": " $i }' /proc/stat
```

The `awk` command prints only the IRQs that have ever fired. Field 1 is the word `intr` and field 2 the total, so field 3 is IRQ 0, which is why it subtracts 3.

> [!NOTE]
> A container shares the VM's kernel, so these are the counts for the whole Docker Desktop VM since it booted, including every other container you run.

::exercise[busiest-irq]

## Who owns each IRQ: /sys/kernel/irq

The kernel publishes each IRQ's details as a directory under `/sys/kernel/irq`, in a format meant for programs rather than people:

```console verify=output
$ ls /sys/kernel/irq/1
actions
chip_name
hwirq
name
per_cpu_count
type
wakeup
```

| File | Meaning |
|---|---|
| `actions` | Names of the handlers registered for this IRQ, comma-separated. |
| `chip_name` | The interrupt controller, for example `GICv3`. |
| `hwirq` | The controller's own number for the line. |
| `type` | `edge` or `level`. |
| `per_cpu_count` | How many times it fired on each CPU, comma-separated. |
| `wakeup` | Whether it may wake the system from sleep. |

A loop prints a compact table:

```bash
for d in /sys/kernel/irq/*; do
    printf '%-4s %-6s %-6s %s\n' "${d##*/}" "$(cat "$d/chip_name")" "$(cat "$d/type")" "$(cat "$d/actions")"
done | sort -n
```

On Apple silicon you'll see the inter-processor interrupts (`IPI`), the CPU's own timer (`arch_timer`), and one level-triggered interrupt for each virtio device: `virtio0`, `virtio1` and so on. The names match the devices in `/sys/bus/virtio/devices`, so you can tell which device raised which interrupt.

::exercise[disk-irq]

Now watch your disk's interrupt at work. Read its counters, write some data with `oflag=direct` (which makes `dd` bypass the page cache, so the disk really has to work), and read them again:

```bash
irq=$(cat ~/lessons/interrupts-and-dma/disk-irq)
cat /sys/kernel/irq/$irq/per_cpu_count
dd if=/dev/zero of=/tmp/irq-test bs=1M count=50 oflag=direct status=none
cat /sys/kernel/irq/$irq/per_cpu_count
rm /tmp/irq-test
```

Some of the per-CPU counters grow as the disk completes the requests: each completion is an interrupt.

## DMA: moving data without the CPU

An interrupt says *a transfer finished*. But who moved the data? If the CPU had to copy every byte between the device and memory, a fast disk or network card would keep it permanently busy. With **DMA** (*direct memory access*), the driver tells the device where in memory the data should go, and the device reads or writes RAM itself. The CPU only sets up the transfer and handles the interrupt at the end.

The kernel's DMA documentation stresses that devices see memory through **bus addresses**, which aren't necessarily the same as the CPU's physical addresses. An **IOMMU**, where present, translates between the two and also stops a device from writing anywhere it likes. Drivers use the kernel's DMA API to get correct bus addresses for their buffers.

You can see that the VM's devices do DMA. Take the network controller as an example. In `lspci -v`, a device that may start transfers on its own is marked as a **bus master**, and sysfs reports how many address bits it can use for DMA:

```bash
net=$(lspci -D -d ::0200 | cut -d' ' -f1)
lspci -v -s "$net"
cat /sys/bus/pci/devices/$net/dma_mask_bits
```

That's how virtio works: the driver places requests in rings of descriptors in memory, the device processes them by DMA, and an interrupt reports completion.

## Talking to devices: memory-mapped I/O and ports

Before any DMA or interrupt, the driver has to give the device instructions. Devices expose **registers**, and there are two ways to reach them:

- **Memory-mapped I/O (MMIO)**: the device's registers appear at physical addresses, and ordinary load and store instructions reach them. PCI devices request such regions through their *BARs* (base address registers); `lspci -v` shows them as `Memory at … [size=…]`.
- **I/O ports**: x86 CPUs also have a separate, small address space reached with the special `in` and `out` instructions, a legacy of the original PC. Many other architectures, Arm included, have no separate port space and use MMIO for everything.

The kernel publishes the map of who owns which addresses in `/proc/iomem` (memory) and `/proc/ioports` (ports). Try it:

```bash
head /proc/iomem
sudo head /proc/iomem
```

> [!LIMITATION]
> Every address in `/proc/iomem` and `/proc/ioports` reads `00000000-00000000` here, even with `sudo`. The kernel prints real addresses only to readers with `CAP_SYS_ADMIN`, which no container in this course's standard lab has. The *names* are real, though: you can still see the interrupt controller, the PCI host window and each PCI device's region. On your own Linux machine, `sudo cat /proc/iomem` shows the full map, including the `System RAM` ranges. Note also that `/proc/interrupts`, the usual table, is masked, and that you can't see the Mac's real interrupt controller or DMA hardware: only what the hypervisor emulates.

## What you learned

- Interrupts let devices signal the CPU instead of being polled; drivers register handlers, and each source gets a Linux IRQ number.
- `/proc/stat`'s `intr` line counts interrupts per IRQ (total first, then IRQ 0, 1, …), and `/sys/kernel/irq/N` shows each IRQ's controller, type, handlers and per-CPU counts.
- DMA lets devices read and write memory directly using bus addresses, with an IOMMU translating where present.
- Drivers reach device registers through memory-mapped I/O (PCI BARs) or, on x86, I/O ports; `/proc/iomem` and `/proc/ioports` map them, but hide addresses without `CAP_SYS_ADMIN`.
