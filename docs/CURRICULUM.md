# Curriculum

Status: **version 2** (2026-12-18). The user asked for the course to "cover all aspects of Linux, not only the high-level stuff" and "also cover the interface with the hardware", so the approved first version (18 modules, 91 lessons) grew to 29 modules and 148 lessons. This file is generated from `docs/curriculum.yaml.txt` by `scripts/generate-curriculum.py`, which also writes `Content/course.json`. Edit the source file, never this one.

## Ground rules

- **Distribution**: Ubuntu 24.04 LTS (noble), arm64 on Apple silicon. Commands, flags, paths and output must match the course image (see ARCHITECTURE.md §3).
- **Lessons**: 8–20 minutes each, with at least one state-checked exercise (usually 2–3). Authoring rules are in `docs/AUTHORING.md`.
- **Lesson ids**: `<module>.<slug>`. Lessons listed here but not yet written are *planned*: the app shows only written lessons, and `verify-content --strict` requires all of them.
- **Environment tags**:

  | Tag | Meaning |
  |---|---|
  | `STD` | the standard learner container |
  | `NET` | plus a `peer` container on a private network (SSH, nginx, DNS for `course.test`) |
  | `LIM` | tighter memory, CPU and PID limits |
  | `SYSD` | systemd as PID 1 (needs `CAP_SYS_ADMIN`; the learner consents first) |
  | `CAP:…` | the listed capabilities in a dedicated lab container, after the learner consents |

  Where an environment can't show a topic fully, the lesson says so in a "What this environment can't show" callout and never fakes output.

## Coverage

The outline was checked against:

- LPIC-1 v5.0 (exams 101 and 102);
- the LPIC-2 4.5 topics (capacity planning, kernel, system startup, filesystems and devices, networking, system maintenance, web, DNS, file and mail services, security);
- the LFCS domains (Essential Commands, Operations and Deployment, Users and Groups, Networking, Storage);
- the RHCSA EX200 objective areas.

The hardware interface has its own module: buses, device files, sysfs, interrupts and DMA, udev, drivers and modules, firmware, disks, sensors and power.

**Out of scope**, because a container on Docker Desktop's VM can't demonstrate them honestly; the related lessons explain them and point to further reading:

- LVM and software RAID (need device-mapper and md devices);
- mounting disk images and activating swap (no loop devices or swap control);
- installing GRUB;
- X11, Wayland and desktop environments;
- printing (CUPS);
- NFS and Samba servers (need kernel servers or privileges beyond the labs);
- SELinux enforcement (Ubuntu uses AppArmor, and the VM supports neither for containers);
- configuring real Wi-Fi and Ethernet hardware.

| Level | Colour | Modules | Lessons |
|---|---|---|---|
| Beginner | green | 5 | 25 |
| Intermediate | blue | 8 | 42 |
| Advanced | orange | 8 | 44 |
| Expert | purple | 8 | 37 |
| **Total** | | **29** | **148** |

---

## Beginner (green)

### Shell basics (`shell-basics`)

Meet the shell, read commands, get help and move around.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Meet the shell** (`meet-the-shell`) | Tell apart terminal, shell and prompt; read the prompt; run first commands. | STD |
| 2 | **Commands, options and arguments** (`command-anatomy`) | Split a command line into command, options and arguments; quote spaces. | STD |
| 3 | **Getting help** (`getting-help`) | Use --help, man (sections, navigation), man -k/apropos, whatis, help and type. | STD |
| 4 | **Finding your way around** (`navigation`) | Use pwd, ls and cd with absolute and relative paths, ~, ., .., cd -. | STD |
| 5 | **Working faster** (`working-faster`) | Use tab completion, history (!!, Ctrl-R) and readline editing keys. | STD |

### Getting to know your system (`system-tour`)

Which Linux is this, who is logged in, and what hardware and resources does it have?

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Which Linux is this?** (`os-and-kernel`) | Identify the distribution and release (/etc/os-release, lsb_release) and the kernel (uname); tell kernel from distribution. | STD |
| 2 | **Who is here and for how long?** (`users-and-uptime`) | Read uptime and load averages; list sessions with who, w, users and last; understand what a login session is. | STD |
| 3 | **Memory, disks and CPUs** (`resources`) | Read free, df -h, nproc, lscpu and lsblk; tell used, free and available memory apart. | STD |
| 4 | **A first look at /proc and /sys** (`proc-and-sys`) | Explore /proc (cpuinfo, meminfo, uptime, per-process folders) and /sys as live views of the kernel, not files on disk. | STD |

### The filesystem (`filesystem`)

The directory tree, listing, managing files, links and finding things.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **The directory tree** (`hierarchy`) | Know what lives in /etc, /home, /usr, /var, /tmp, /proc, /dev (FHS). | STD |
| 2 | **Listing in depth** (`listing`) | Read ls -l, -a, -h, file types, timestamps; use file and stat. | STD |
| 3 | **Creating, copying, moving and deleting** (`manipulating-files`) | Use mkdir -p, touch, cp -r, mv, rm, rmdir safely; use globs. | STD |
| 4 | **Links and inodes** (`links`) | Create hard and symbolic links; explain inodes; find broken links; readlink. | STD |
| 5 | **Finding files** (`finding-files`) | Search with find (name, type, size, mtime, -exec) and locate commands with which and type -a. | STD |

### Files and text (`files-and-text`)

Read, edit, search, slice and compare text files.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Reading files** (`reading-files`) | Use cat, less, head, tail -n, tail -f. | STD |
| 2 | **Editing with nano** (`editing`) | Open, edit, search and save files in nano; know its key shortcuts. | STD |
| 3 | **Vim essentials** (`vim-essentials`) | Move between vim's modes; move, edit, delete, yank and put; search and replace; save and quit; vimtutor. | STD |
| 4 | **Searching text with grep** (`grep`) | Use grep -i, -n, -r, -v, -c, -w and basic regular expressions. | STD |
| 5 | **Counting, sorting and slicing** (`text-tools`) | Use wc, sort (-n, -r, -k, -t), uniq -c, cut and tr. | STD |
| 6 | **Comparing and patching files** (`comparing-files`) | Compare with diff, diff -u and cmp; create and apply a patch with patch. | STD |

### Permissions (`permissions`)

Owners, groups, permission bits, chmod, sudo and special bits.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Users, groups and ownership** (`ownership`) | Use id and groups; read owner and group in ls -l; why root is special. | STD |
| 2 | **Reading permission bits** (`permission-bits`) | Read rwx for user/group/other; what r, w, x mean for directories vs files. | STD |
| 3 | **Changing permissions with chmod** (`chmod`) | Use symbolic and octal modes; choose sensible permissions. | STD |
| 4 | **Ownership and sudo** (`chown-and-sudo`) | Use chown and chgrp; run single commands as root with sudo. | STD |
| 5 | **umask and special bits** (`special-bits`) | Predict modes from umask; setuid, setgid directories, sticky /tmp; find setuid binaries. | STD |

---

## Intermediate (blue)

### Processes (`processes`)

PIDs, monitoring, signals, job control, priorities and limits.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **What is a process?** (`what-is-a-process`) | PIDs, PPIDs and the process tree; ps aux, ps -ef, --forest, pstree. | STD |
| 2 | **Watching processes** (`monitoring`) | Read top and htop; inspect /proc/<pid>; find what uses a file with lsof. | STD |
| 3 | **Signals** (`signals`) | kill, pkill, killall, pgrep; SIGTERM vs SIGKILL vs SIGINT vs SIGHUP. | STD |
| 4 | **Job control** (`job-control`) | &, Ctrl-Z, jobs, fg, bg, nohup, disown. | STD |
| 5 | **Priorities and resource limits** (`priorities-and-limits`) | nice and renice; ulimit and prlimit; limits.conf. | STD |

### Pipes and redirection (`pipes-and-redirection`)

Streams, pipelines, substitution, here-docs and command lists.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Standard streams** (`streams`) | stdin, stdout, stderr; >, >>, 2>, 2>&1, &>, /dev/null. | STD |
| 2 | **Pipes and filters** (`pipes`) | Build pipelines; tee; pipefail and PIPESTATUS. | STD |
| 3 | **Command substitution and xargs** (`substitution-and-xargs`) | $( ); xargs, -0 with find -print0, -n and -I. | STD |
| 4 | **Here-docs and process substitution** (`heredocs`) | <<EOF, <<-, <<<, <( ) and >( ). | STD |
| 5 | **Combining commands** (`command-lists`) | Sequencing with ;, && and OR lists, negation with !; grouping with { } and subshells ( ); exit statuses. | STD |

### Regular expressions and text processing (`text-processing`)

Regular expressions, sed, awk and tools for structured data.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Regular expressions** (`regex-basics`) | Anchors, classes, quantifiers and groups in POSIX basic regular expressions. | STD |
| 2 | **Extended regular expressions** (`extended-regex`) | ERE with grep -E, alternation, back-references, grep -o, -P differences. | STD |
| 3 | **Editing streams with sed** (`sed`) | Substitute, address lines and ranges, delete, insert, in-place edits with backups. | STD |
| 4 | **Programming with awk** (`awk`) | Fields, patterns, BEGIN/END, variables, arrays and printf; mawk vs gawk. | STD |
| 5 | **Structured data: CSV, columns and JSON** (`structured-data`) | join, paste, comm, column, sort -t; query JSON with jq. | STD |

### Archives, compression and backups (`archives-and-backups`)

tar, compression, rsync backups and disk images.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Archives with tar** (`tar`) | Create, list, extract and append archives; preserve permissions; exclude paths. | STD |
| 2 | **Compression tools** (`compression`) | gzip, bzip2, xz, zstd, zip; trade-offs; compressed tar archives. | STD |
| 3 | **Backups with rsync** (`rsync-backups`) | Mirror with rsync -a, --delete, dry runs, hard-link snapshots with --link-dest. | STD |
| 4 | **Disk images and verified restores** (`disk-images`) | dd, block sizes, sparse files, checksums and testing a restore. | STD |

### Package management (`package-management`)

apt, dpkg, repositories, software outside apt and shared libraries.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **apt basics** (`apt-basics`) | apt update/search/show/install/remove/purge; upgrade vs index refresh. | STD |
| 2 | **Querying installed packages** (`dpkg-queries`) | dpkg -l, -L, -S, apt-cache policy, apt-mark. | STD |
| 3 | **Repositories and sources** (`repositories`) | Read deb822 ubuntu.sources; components, pockets, Signed-By; other distributions' package systems. | STD |
| 4 | **Software outside apt** (`beyond-apt`) | Install a local .deb; build from a source tarball with make into /usr/local. | STD |
| 5 | **Shared libraries** (`shared-libraries`) | ldd, ld.so.conf.d, ldconfig, LD_LIBRARY_PATH; fix a missing library. | STD |

### Users and groups (`users-and-groups`)

Account databases, users, groups, sudo, su, password policy and ACLs.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **The account databases** (`account-files`) | Read /etc/passwd, /etc/group, /etc/shadow; getent. | STD |
| 2 | **Managing users** (`managing-users`) | adduser/useradd, usermod, passwd, deluser/userdel. | STD |
| 3 | **Managing groups** (`managing-groups`) | groupadd, usermod -aG, gpasswd; when membership takes effect. | STD |
| 4 | **sudo and sudoers** (`sudoers`) | Drop-ins in /etc/sudoers.d; visudo -c; least privilege rules. | STD |
| 5 | **Switching users** (`switching-users`) | su -, sudo -u, sudo -i; login vs non-login shells. | STD |
| 6 | **Passwords, aging and PAM** (`password-policy`) | chage, /etc/login.defs, password hashes, PAM stacks and pam_pwquality. | STD |
| 7 | **Access control lists** (`acls`) | setfacl, getfacl, masks and default ACLs. | STD |

### Shell environment (`shell-environment`)

Variables, startup files, aliases, functions, prompts and tmux.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Environment variables** (`environment-variables`) | Shell vs environment variables; export, env, PATH. | STD |
| 2 | **Startup files** (`startup-files`) | Which files bash reads (profile, bashrc, bash_logout) for login and interactive shells. | STD |
| 3 | **Aliases and functions** (`aliases-and-functions`) | Define, persist and inspect aliases and shell functions; when to use which. | STD |
| 4 | **Prompt and readline** (`prompt-and-readline`) | Customise PS1 escapes; configure readline with ~/.inputrc. | STD |
| 5 | **Terminal multiplexing with tmux** (`tmux`) | Sessions, windows, panes; detach and reattach. | STD |

### Shell scripting (`shell-scripting`)

Scripts, expansion, conditions, loops, functions and robust scripts.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Your first script** (`first-script`) | Shebang, chmod +x, PATH; running vs sourcing. | STD |
| 2 | **Variables, quoting and expansion** (`expansion`) | Quoting rules, parameter expansion, arithmetic and arrays. | STD |
| 3 | **Conditions and exit status** (`conditions`) | $?, [[ ]], test, if/elif, case. | STD |
| 4 | **Loops** (`loops`) | for, while read, until; break and continue. | STD |
| 5 | **Functions** (`functions`) | Functions, local variables, arguments and return codes. | STD |
| 6 | **Robust scripts** (`robust-scripts`) | Arguments, getopts, set -euo pipefail, trap, shellcheck. | STD |

---

## Advanced (orange)

### systemd and services (`systemd`)

Units, services, timers, targets, time and locales.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Init and units** (`units`) | PID 1, unit types, systemctl list-units and status. | SYSD |
| 2 | **Managing services** (`managing-services`) | start/stop/restart/reload/enable/disable/mask. | SYSD |
| 3 | **Writing a service** (`writing-units`) | Unit files, ExecStart, Restart=, User=, daemon-reload, systemd-analyze verify. | SYSD |
| 4 | **Scheduling: timers, cron and at** (`timers`) | .timer units, crontab, at, OnCalendar and systemd-analyze calendar. | SYSD |
| 5 | **Targets and dependencies** (`targets`) | Wants/Requires/After, targets, list-dependencies, systemd-analyze. | SYSD |
| 6 | **Time, time zones and locales** (`time-and-locale`) | timedatectl, /etc/localtime, TZ, locale-gen, LANG/LC_*. | SYSD |

### Logs (`logs`)

syslog, the journal, rotation and log analysis.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Log files and syslog** (`syslog`) | /var/log, rsyslogd, logger, facilities and severities. | STD |
| 2 | **The journal** (`journalctl`) | journalctl filters, priorities, units, output formats. | SYSD |
| 3 | **Log rotation** (`logrotate`) | logrotate configuration, -d and -f. | STD |
| 4 | **Analysing logs** (`analysis`) | Analyse a real nginx access log from the peer with grep/awk/sort/uniq. | NET |

### Linux and hardware (`hardware`)

How the kernel talks to devices: buses, device files, sysfs, interrupts, udev, drivers and firmware.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **How Linux talks to hardware** (`how-hardware-talks`) | Kernel, drivers and buses; identify devices with lspci, lsusb and lshw; what a virtual machine exposes. | STD |
| 2 | **Device files** (`device-files`) | Block vs character devices, major/minor numbers, /dev, mknod, null/zero/random/tty. | STD |
| 3 | **Devices in /sys** (`sysfs`) | /sys/class, /sys/block, /sys/bus; device attributes; udevadm info. | STD |
| 4 | **Interrupts, DMA and I/O** (`interrupts-and-dma`) | What IRQs and DMA are; read interrupt counters in /proc/stat and /sys/kernel/irq; what this VM hides. | STD |
| 5 | **udev and device naming** (`udev`) | udev rules syntax, matching attributes, persistent names, udevadm. | STD |
| 6 | **Drivers, modules and firmware** (`drivers-and-modules`) | Loadable modules (lsmod, modinfo, modprobe), built-in drivers, firmware files; limits inside a container. | STD |
| 7 | **Disks, sensors and power** (`storage-and-power`) | Disk identity and health (lsblk, smartctl), sensors, power supplies and ACPI in /sys; honest VM limits. | STD |

### Storage (`storage`)

Disks, usage, partitions, filesystems, mounting and internals.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Disks and filesystems at a glance** (`overview`) | lsblk, df -h, findmnt; block devices, filesystems, mount points. | STD |
| 2 | **Disk usage** (`disk-usage`) | du, ncdu, find -size; find what fills a disk. | STD |
| 3 | **Partitions** (`partitions`) | Partition image files with sfdisk/fdisk/parted; GPT vs MBR. | STD |
| 4 | **Making and checking filesystems** (`mkfs`) | mkfs.ext4/xfs/vfat on image files; dumpe2fs, e2fsck; mkswap. | STD |
| 5 | **Mounting and fstab** (`mounting`) | mount, tmpfs and bind mounts, mount options, /etc/fstab, findmnt --verify. | CAP:SYS_ADMIN |
| 6 | **Filesystem internals** (`filesystem-internals`) | Superblock, inodes, journaling, debugfs, extended attributes. | STD |

### Networking fundamentals (`networking-fundamentals`)

IP addressing, interfaces, routes, DNS, sockets and configuration.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **IP addresses and subnets** (`ip-addressing`) | IPv4 and IPv6 notation, CIDR, subnet masks, private ranges, ipcalc. | STD |
| 2 | **Interfaces and routes** (`addresses-and-routes`) | ip addr, ip route, default gateway, ping. | NET |
| 3 | **Name resolution** (`dns`) | /etc/hosts, nsswitch, resolv.conf, getent, dig. | NET |
| 4 | **Ports and sockets** (`sockets`) | TCP/UDP, ports, ss -tulpn, nc listeners. | NET |
| 5 | **Network configuration files** (`network-configuration`) | netplan, systemd-networkd and resolved configuration; what Docker manages for you. | STD |

### Network tools and troubleshooting (`network-tools`)

curl, SSH, file transfer, troubleshooting and packet capture.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **HTTP from the command line** (`http`) | curl and wget: headers, methods, status codes, redirects. | NET |
| 2 | **SSH** (`ssh`) | Keys, ssh-copy-id, ~/.ssh/config, known_hosts. | NET |
| 3 | **Copying files over the network** (`file-transfer`) | scp, sftp, rsync over SSH. | NET |
| 4 | **Troubleshooting connectivity** (`troubleshooting`) | ping, tracepath, mtr, nc; layered diagnosis. | NET |
| 5 | **Capturing packets** (`packet-capture`) | tcpdump filters, reading a capture, seeing a TCP handshake. | NET |

### Network services (`network-services`)

Web server, reverse proxy, DNS server, TLS certificates and mail.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Serving a website with nginx** (`web-server`) | Install and run nginx, server blocks, document roots, logs, nginx -t. | STD |
| 2 | **Reverse proxy** (`reverse-proxy`) | proxy_pass to a backend, headers, upstream errors. | STD |
| 3 | **Running a DNS server** (`dns-server`) | dnsmasq records, testing with dig. | STD |
| 4 | **TLS certificates with OpenSSL** (`tls-certificates`) | Keys, CSRs, a private CA, signing, inspecting certificates, HTTPS in nginx. | STD |
| 5 | **Local mail** (`mail`) | MTA basics with postfix (local only), mail, aliases, the mail queue. | STD |

### Security hardening (`security`)

Least privilege, SSH, firewalls, integrity, auditing and updates.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Least privilege** (`least-privilege`) | Audit accounts, sudo rules, setuid files and world-writable files. | STD |
| 2 | **Hardening SSH** (`ssh-hardening`) | sshd_config drop-ins, key-only auth, sshd -t. | NET |
| 3 | **Firewalls with nftables and ufw** (`firewall`) | nft tables, chains, rules; ufw basics; test from the peer. | CAP:NET_ADMIN |
| 4 | **Checksums, signatures and GPG** (`integrity`) | sha256sum -c, baselines, GPG sign and verify. | STD |
| 5 | **Auditing logins and privileges** (`auditing-logins`) | last, lastb, lastlog, faillog, auth.log and sudo logs. | STD |
| 6 | **Updates and mandatory access control** (`updates-and-mac`) | unattended-upgrades, AppArmor profiles and modes; SELinux concepts. | STD |

---

## Expert (purple)

### Processes and memory internals (`process-internals`)

fork and exec, signals, virtual memory, memory pressure and scheduling.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **fork, exec and wait** (`fork-and-exec`) | How processes are created; strace -f a shell; exit statuses and wait. | STD |
| 2 | **Signals, zombies and orphans** (`signals-in-depth`) | Signal handling and masks, zombies, orphans and reaping, trap. | STD |
| 3 | **Virtual memory** (`virtual-memory`) | Address spaces, /proc/<pid>/maps, smaps, pmap, RSS vs VSZ. | STD |
| 4 | **Page cache and the OOM killer** (`memory-pressure`) | Page cache, swap concepts, memory.events, OOM kills. | LIM |
| 5 | **Scheduling and CPU affinity** (`scheduling`) | CFS, nice, chrt policies, taskset, what needs CAP_SYS_NICE. | STD |

### Namespaces and cgroups (`namespaces-and-cgroups`)

The isolation and resource-control building blocks of containers.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Namespaces you're already in** (`namespaces-intro`) | /proc/self/ns, lsns, what a container is isolated from. | STD |
| 2 | **Creating namespaces** (`unshare`) | unshare UTS/PID/mount/user namespaces; nsenter. | CAP:SYS_ADMIN |
| 3 | **cgroup v2 hierarchy** (`cgroups-intro`) | /sys/fs/cgroup, cpu.max, memory.max, pids.max. | LIM |
| 4 | **Limits in action** (`cgroup-limits`) | Hit pids and memory limits; read memory.events and pids.events. | LIM |
| 5 | **Creating cgroups** (`cgroup-create`) | Create a child cgroup, move a process, limit CPU, measure. | CAP:SYS_ADMIN |

### Performance and tracing (`performance`)

A method for performance work, CPU, memory, I/O and tracing.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **A method for performance work** (`method`) | The USE method; load averages vs CPU usage. | STD |
| 2 | **CPU and memory** (`cpu-and-memory`) | stress-ng, top, vmstat, mpstat, pidstat, free. | LIM |
| 3 | **Disk I/O** (`io`) | iostat, pidstat -d, dd and fio. | STD |
| 4 | **Tracing system calls** (`strace`) | strace -f -e -c -p; diagnose a failing program. | STD |
| 5 | **perf and eBPF** (`perf-and-ebpf`) | Sampling profilers and eBPF concepts; what this VM allows. | STD |

### Building and debugging software (`building-and-debugging`)

Compiling, make, ELF and linking, gdb, core dumps and valgrind.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Compiling a C program** (`compiling-c`) | Preprocess, compile, assemble and link with gcc; warnings and optimisation. | STD |
| 2 | **Build automation with make** (`make`) | Makefile rules, targets, prerequisites, variables and incremental builds. | STD |
| 3 | **ELF files and linking** (`elf-and-linking`) | readelf, nm, objdump, ldd; static vs dynamic linking. | STD |
| 4 | **Debugging with gdb** (`gdb`) | Breakpoints, stepping, backtraces and inspecting variables. | STD |
| 5 | **Core dumps and memory errors** (`core-dumps-and-valgrind`) | ulimit -c, core files, post-mortem gdb; valgrind memcheck. | STD |

### Kernel and boot basics (`kernel-and-boot`)

Kernel and user space, sysctl, the boot process and initramfs.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Kernel and user space** (`kernel-and-userspace`) | The syscall boundary; uname, /proc/version; containers share the host kernel. | STD |
| 2 | **sysctl and /proc/sys** (`sysctl`) | Read parameters, persistence in /etc/sysctl.d, namespaced parameters. | STD |
| 3 | **How Linux boots** (`boot-process`) | Firmware/UEFI, GRUB, kernel command line, initramfs, init; what this VM shows. | STD |
| 4 | **Building an initramfs** (`initramfs`) | Build and inspect an initramfs with BusyBox and cpio; lsinitramfs. | STD |

### Advanced networking (`advanced-networking`)

Network namespaces, veth, bridges, routing, NAT and traffic control.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Network namespaces and veth pairs** (`network-namespaces`) | ip netns, veth pairs, addressing two namespaces. | CAP:NET_ADMIN+SYS_ADMIN |
| 2 | **Bridges** (`bridges`) | Linux bridges connecting several namespaces. | CAP:NET_ADMIN+SYS_ADMIN |
| 3 | **Routing and NAT** (`routing-and-nat`) | ip_forward, routes between namespaces, masquerading with nftables. | CAP:NET_ADMIN+SYS_ADMIN |
| 4 | **Traffic control** (`traffic-control`) | tc qdiscs; add delay and loss with netem; measure the effect. | CAP:NET_ADMIN+SYS_ADMIN |

### Security internals (`security-internals`)

Capabilities, seccomp, Linux security modules and privilege escalation.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **Capabilities** (`capabilities`) | Capability sets, capsh --decode, file capabilities with setcap/getcap. | STD |
| 2 | **seccomp** (`seccomp`) | What seccomp filters are; Seccomp status in /proc; Docker's default profile. | STD |
| 3 | **Linux security modules** (`lsm`) | AppArmor and SELinux concepts; reading profiles; what the VM supports. | STD |
| 4 | **Privilege escalation pitfalls** (`privilege-escalation`) | Dangerous setuid files, PATH hijacking, writable scripts run by root, sudo misconfigurations; how to audit. | STD |

### Containers from first principles (`containers`)

Build a container by hand from rootfs, namespaces and layers.

| # | Lesson | Learning objectives | Env |
|---|---|---|---|
| 1 | **A container is a process** (`container-is-a-process`) | Namespaces, cgroups, capabilities and rootfs observed in your own container. | STD |
| 2 | **Building a root filesystem** (`rootfs`) | A BusyBox rootfs and chroot. | STD |
| 3 | **A container by hand** (`by-hand`) | unshare + chroot + /proc into a working container. | CAP:SYS_ADMIN |
| 4 | **Images and layers** (`images-and-layers`) | Build an OCI image layout by hand; overlayfs copy-up and whiteouts. | CAP:SYS_ADMIN |
| 5 | **Container runtimes** (`container-runtimes`) | OCI runtime spec, runc and containerd roles, rootless containers and user namespaces. | STD |

