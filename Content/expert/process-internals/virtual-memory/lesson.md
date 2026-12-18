# Virtual memory

`ps aux` shows two memory columns, `VSZ` and `RSS`, and they rarely agree. A process can have gigabytes of `VSZ` and a few megabytes of `RSS`, and adding up everybody's `RSS` usually gives more than the machine has. Both puzzles come from **virtual memory**: every process sees its own private address space, and the kernel only puts real memory behind the parts that are actually used. In this lesson you'll read a process's address space from `/proc`, measure its memory three ways, and watch the kernel hand out memory lazily.

## One address space per process

Each process gets a **virtual address space**: a huge range of addresses (on 64-bit Linux, many terabytes) that belongs to it alone. Address `0xaaaab2ae0000` in one process has nothing to do with the same number in another. The CPU's memory-management unit (MMU) translates virtual addresses to physical memory one **page** at a time, using per-process **page tables** that the kernel maintains. A page is 4 KiB here:

```console verify=output
$ getconf PAGESIZE
4096
```

Most of the address space is empty. The parts in use are **mappings** (also called VMAs, virtual memory areas): ranges of addresses with a purpose and permissions. The key idea: a mapping is a cheap promise, and physical pages are attached to it only when needed.

## Reading the map: /proc/PID/maps

`/proc/<pid>/maps` lists a process's mappings, one per line. `self` means "the process reading the file", so this shows `cat`'s own address space:

```bash
cat /proc/self/maps
```

Each line has six columns, documented in proc_pid_maps(5):

| Column | Example | Meaning |
|---|---|---|
| address | `aaaab2ae0000-aaaab2ae7000` | Start and end of the mapping |
| perms | `r-xp` | read, write, execute; `p` private (copy-on-write) or `s` shared |
| offset | `0000f000` | Offset into the file, for file mappings |
| dev | `00:41` | Device of the file |
| inode | `318` | Inode of the file; 0 means no file |
| pathname | `/usr/bin/cat` | The file, a pseudo-name in brackets, or blank for anonymous memory |

Reading from low addresses to high, you'll find the classic layout:

- **The program itself**, mapped from `/usr/bin/cat` several times: `r-xp` is the code (*text*), `r--p` read-only data, `rw-p` writable data. Uninitialised data (BSS) follows as an anonymous `rw-p` mapping.
- **`[heap]`**: memory that `malloc()` gets by growing the data segment with `brk()`.
- **Shared libraries** such as `libc.so.6` and the dynamic loader `ld-linux-…`, each again split into code, read-only and writable parts, plus memory-mapped files such as locale data. Large `malloc()` requests and `mmap()` calls also land in this area, as lines with no pathname.
- **`[vvar]` and `[vdso]`**: a tiny library the kernel maps into every process, so that calls like `clock_gettime()` can run without entering the kernel (vdso(7)).
- **`[stack]`**: the main thread's stack, which grows downwards.

The pseudo-names are easy to pick out:

```console verify=output
$ grep -o -E '\[(heap|stack|vdso)\]' /proc/self/maps | sort
[heap]
[stack]
[vdso]
```

The addresses change every time you run a program, because of **address space layout randomisation** (ASLR), which makes memory-corruption exploits harder. `randomize_va_space` 2 means full randomisation, including the heap. Here two `grep` processes see their stacks at two different addresses:

```console verify=output
$ cat /proc/sys/kernel/randomize_va_space
2
$ for i in 1 2; do grep '\[stack\]' /proc/self/maps; done | cut -d- -f1 | uniq | wc -l
2
```

> [!NOTE]
> Reading another process's `maps`, `smaps` or `smaps_rollup` requires the same permission as attaching a debugger (a *ptrace access mode* check). You can read your own processes' files; root in this container can't read yours, because it lacks `CAP_SYS_PTRACE`.

## pmap: the map with sizes

`pmap` (from procps) prints the same mappings with their sizes. `-x` adds what's resident:

```bash
pmap -x $$
```

The columns are `Address`, `Kbytes` (the mapping's size), `RSS` (how much of it is in RAM), `Dirty` (modified pages) and `Mode`, followed by the name; `[ anon ]` marks anonymous memory. The last line totals them. For each mapping, `Kbytes` is what was *promised*, `RSS` is what's *used*.

## VSZ, RSS and PSS

Three measurements answer three different questions:

| Measure | Where | Question it answers |
|---|---|---|
| **VSZ** / `VmSize` | `ps`, `/proc/PID/status` | How much address space is mapped? Includes untouched memory and whole libraries. |
| **RSS** / `VmRSS` | `ps`, `/proc/PID/status` | How many of its pages are in RAM right now? Shared pages count in full for every process that maps them. |
| **PSS** | `/proc/PID/smaps_rollup` | What's its fair share? Each resident page is divided by the number of processes mapping it. |

The kernel's proc documentation gives the example: a process with 1000 pages of its own and 1000 shared with one other process has a PSS of 1500 pages. Summing PSS over all processes gives a meaningful total; summing RSS double-counts every shared library.

`/proc/<pid>/status` breaks `VmRSS` into `RssAnon` (anonymous memory: heap, stack, `malloc`), `RssFile` (pages of mapped files, mostly program code and libraries) and `RssShmem` (shared memory):

```bash
grep -E '^(VmSize|VmRSS|RssAnon|RssFile|RssShmem)' /proc/$$/status
```

`/proc/<pid>/smaps` has a block of figures for every mapping, and `/proc/<pid>/smaps_rollup` adds them all up into one block, with `Pss_Anon`, `Pss_File` and `Pss_Shmem` on top:

```bash
cat /proc/$$/smaps_rollup
```

In both, `Shared_Clean`/`Shared_Dirty` are pages also mapped by another process, and `Private_Clean`/`Private_Dirty` are pages only this process maps. *Shared* here means "mapped more than once", whatever the mapping's flags.

::exercise[rss-versus-pss]

## Lazy allocation

Asking for memory and using it are two separate events. `malloc()` (for large requests) and `mmap()` only create a mapping: the kernel records "these addresses are valid" and returns. The first time the program *touches* a page, the CPU raises a **page fault**, and the kernel then finds a free physical page, fills it with zeros, and maps it in. Your lesson folder has `lazy.c`, which mallocs 256 MiB and reports how its `VmSize` and `VmRSS` change:

```console verify=output
$ cd ~/lessons/virtual-memory
$ gcc -Wall -o lazy lazy.c
$ ./lazy
after malloc:          VmSize  +256 MiB   VmRSS    +0 MiB
after touching it:     VmSize  +256 MiB   VmRSS  +256 MiB
after free:            VmSize    +0 MiB   VmRSS    +0 MiB
```

The `malloc()` grew the address space at once and used no RAM. Writing one byte into each 4 KiB page made every page resident. `free()` of a large block unmaps it, giving both back.

> [!TIP]
> If you change `lazy.c` to touch only half the block, RSS may grow by slightly more than half. This kernel has **transparent huge pages** set to `always` (`/sys/kernel/mm/transparent_hugepage/enabled`), so it may back an aligned 2 MiB stretch of anonymous memory with one huge page at the first touch. `AnonHugePages` in `smaps` shows how much.

The same laziness is behind copy-on-write after `fork()`, and behind memory you `malloc()` "just in case": it costs address space, not RAM.

::exercise[lazy-reservation]

## Overcommit

If allocations only reserve address space, the kernel can promise more memory than exists, betting that much of it will never be touched. That's **overcommit**, controlled by `vm.overcommit_memory` (kernel documentation, *Overcommit Accounting*):

| Value | Mode |
|---|---|
| 0 | Heuristic, the usual default: obvious overcommits are refused, the rest is allowed |
| 1 | Always overcommit: never refuse an allocation for lack of memory |
| 2 | Don't overcommit: total commitments may not exceed swap plus `overcommit_ratio` percent (default 50) of RAM; allocations fail with an error instead |

```console verify=output
$ cat /proc/sys/vm/overcommit_memory
1
```

This VM, Docker Desktop's, always overcommits. `/proc/meminfo` shows how much has been promised (`Committed_AS`) against the limit mode 2 would enforce (`CommitLimit`):

```bash
grep -E '^(CommitLimit|Committed_AS)' /proc/meminfo
```

The price of overcommit is that running out of memory isn't reported when you allocate. It surfaces later, when a page fault finds no free page, and then the kernel has to reclaim memory or kill something. That's the subject of the next lesson.

## What you learned

- Every process has its own virtual address space, made of mappings, which the MMU translates to physical pages through page tables.
- `/proc/PID/maps` and `pmap -x` show the layout: program text and data, `[heap]`, libraries and anonymous mmaps, `[vdso]` and `[stack]`, randomised by ASLR.
- VSZ counts mapped address space, RSS counts resident pages, and PSS divides shared pages among the processes sharing them (`smaps_rollup`).
- Memory is allocated lazily: a page gets RAM at its first touch, so reserving costs nothing until it's used.
- `vm.overcommit_memory` decides whether the kernel may promise more than it has; this VM always overcommits (1).
