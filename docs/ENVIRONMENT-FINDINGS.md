# Environment findings

Observed on 2026-12-18 (rows 3, 4b, 5 and 6 confirmed during Phase 3) on this Mac with Docker Desktop 4.103.0 (engine 29.10.2, Linux VM kernel `7.0.14-linuxkit`, `aarch64`) in a container from the course image (first `linuxcourse/course:3f61694a51d6`; the course is now verified against `a1797b84e23c`). These are the empirical checks listed in ARCHITECTURE.md §16. Lessons may rely only on what is recorded here.

| # | Claim | Observed | Result |
|---|---|---|---|
| 1 | The standard container has Docker's default capability set | `CapEff` decodes to `cap_chown, cap_dac_override, cap_fowner, cap_fsetid, cap_kill, cap_setgid, cap_setuid, cap_setpcap, cap_net_bind_service, cap_net_raw, cap_sys_chroot, cap_mknod, cap_audit_write, cap_setfcap` (14) | ✔ matches §4 |
| 2 | `man` works after `unminimize` | `man ls` renders `LS(1) User Commands LS(1)` | ✔ |
| 3 | systemd lab boots with `SYS_ADMIN` only | Boots with `--cap-add SYS_ADMIN --cgroupns=private` plus the entrypoint that remounts `/sys/fs/cgroup` read-write before `exec /sbin/init`; `systemctl is-system-running` reports `running`. The 7 systemd-lab lessons verify against it | ✔ (see AUTHORING §4) |
| 4 | `unshare --user` fails without `SYS_ADMIN` | `unshare: unshare failed: Operation not permitted` | ✔ (it fails, as the research said) |
| 4b | `unshare` works with `SYS_ADMIN` | user, pid, mount and uts namespaces work in the `sys-admin` lab (`namespaces-and-cgroups.unshare`, `containers.by-hand`) | ✔ (see AUTHORING §4) |
| 5 | cgroupfs writable in the `sys-admin` lab | After remounting read-write, child cgroups can be created and limited (`namespaces-and-cgroups.cgroup-create`). Controllers must be enabled only after moving every process into a leaf cgroup. Without SYS_ADMIN: `/sys/fs/cgroup` is `cgroup2 ro,nosuid,nodev,noexec` | ✔ (see AUTHORING §4) |
| 6 | `ping` with the default `NET_RAW` | `net.ipv4.ping_group_range = 0 2147483647`, so unprivileged ICMP sockets are allowed too; pinging the peer works in the `net` lab | ✔ |
| 7 | `dmesg` fails, perf restricted | `dmesg: read kernel buffer failed: Operation not permitted`; `perf_event_paranoid = 2` | ✔ these are the exact errors Expert lessons will show |
| 8 | Pre-cached packages install offline | with `--network none`, `apt-get install --no-download cowsay` gives `Status: install ok installed` | ✔ |
| 9 | Bracketed paste never executes inserted commands | In the app, Run on a three-command block in `systemd.managing-services` put all three commands at the prompt, highlighted and not executed; `systemctl is-enabled nginx` stayed `disabled` until Return would be pressed. Ctrl-C discarded them | ✔ |
| 10 | `man -k snapshot` finds `ps` | `ps (1) - report a snapshot of the current processes.` | ✔ |
| — | AppArmor in Docker Desktop's VM | `/sys/module/apparmor` absent | the systemd lab needs no `apparmor=unconfined` |

## New finding: root can't inspect other users' processes

`/proc/<pid>/environ` and `/proc/<pid>/cwd` of a learner-owned process return **Permission denied even to root** inside the container. Access to them is a ptrace-mode check, and Docker's default capability set has no `CAP_SYS_PTRACE`. The first full `verify-content` run caught this: the three terminal-location exercises failed. `checklib.sh` now inspects the learner's shells *as the learner* (`runuser -u learner`), which the kernel allows because the UIDs match.

This matters for content too. The Processes module must not show root reading another user's `/proc/<pid>/environ` as if it worked. Exploring your own processes through `/proc` works normally.

Many more environment facts found while writing the course (seccomp-blocked syscalls, read-only `/proc/sys`, available qdiscs, core dumps, login records and more) are in `docs/AUTHORING.md` §4.
