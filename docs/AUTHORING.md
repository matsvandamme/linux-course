# Authoring lessons

This is the rulebook for writing Linux Course lessons. Read all of it before writing anything. The finished Beginner module `Content/beginner/shell-basics/` is the reference implementation: copy its structure, tone and level of care.

## 1. Non-negotiables

1. **Research every fact, never write from memory.** Before writing a lesson, look up each command, flag, file path and behaviour in primary sources:
   - man pages for Ubuntu 24.04 (`https://manpages.ubuntu.com/manpages/noble/...`) or the man pages *inside the container* (`man`, `--help`);
   - upstream docs (GNU, kernel.org, systemd.io, nginx.org, …);
   - the LPI Learning Materials.

   Then **confirm it in the real container**. List the primary sources in the manifest's `sources` (https URLs, or a book title). Community answers may point you somewhere, but they are never the final authority.
2. **Never fake output.** A `console` transcript may only show output you actually observed in the course container, and its block must be marked `verify=output` so that `verify-content` re-checks it. If the output varies between runs (dates, PIDs, sizes, addresses, timings), show the command in a `bash` block **without** output, describe what the learner will see in prose, or filter it to something stable (for example `| head -1`, `--format`). When a topic can't be shown in this environment, say so in a `> [!LIMITATION]` callout and teach what *can* be shown.
3. **Checks judge state, never typed text.** A check script inspects files, permissions, users, packages, processes, sockets, units and `/proc`. It must never read `~/.bash_history` or the terminal scrollback; the validator rejects `bash_history`, `HISTFILE`, `fc -l` and `history `.
4. **Every exercise must pass `verify-content`:** a fresh container plus the exercise's setup makes the check **fail**; the reference solution makes it **pass**; Reset Lesson makes it **fail** again. A lesson isn't finished until its run reports 0 failures.
5. **Stay inside your module.** Only create or change files under `Content/<level>/<your-module>/`. Never edit `course.json`, `Docker/`, the Swift code, other modules or the docs. If you need a package that isn't installed, a change to `checklib.sh`, or a different lesson slug or order, **say so in your final report**; don't work around it silently.

## 2. Files of a lesson

```
Content/<level>/<module>/<slug>/
├── lesson.json          manifest (schema below)
├── lesson.md            the lesson text
├── reset.sh             optional: undo system-wide changes (runs as root)
└── exercises/<exercise-id>/
    ├── setup.sh         optional but usual: prepare the starting state (root)
    ├── solution.sh      reference solution (runs as the learner)
    └── check.sh         grader (runs as root)
```

The slugs and titles are fixed by `Content/course.json` and `docs/curriculum.yaml.txt` (one line per lesson, with its objectives and lab tag). Use exactly those slugs and titles.

### lesson.json

```json
{
  "schemaVersion": 1,
  "id": "<module>.<slug>",
  "title": "<exact title from the curriculum>",
  "level": "beginner|intermediate|advanced|expert",
  "module": "<module>",
  "prerequisites": [],
  "estimatedMinutes": 12,
  "environment": { "lab": "standard", "capabilities": [] },
  "sources": [ { "title": "…", "url": "https://…" } ],
  "exercises": [
    {
      "id": "kebab-case-id",
      "title": "Short title",
      "prompt": "What to achieve, in Markdown. Name the exact files or paths involved.",
      "hints": ["gentle nudge", "more specific", "nearly the answer"],
      "setup": "exercises/<id>/setup.sh",
      "solution": "exercises/<id>/solution.sh",
      "check": "exercises/<id>/check.sh",
      "timeoutSeconds": 10
    }
  ]
}
```

- **Lab mapping.** Translate the curriculum's environment tag into `environment`:

  | Curriculum tag | `environment` |
  |---|---|
  | `STD` | `{"lab":"standard","capabilities":[]}` |
  | `NET` | `{"lab":"net","capabilities":[]}` |
  | `LIM` | `{"lab":"limits","capabilities":[]}` |
  | `SYSD` | `{"lab":"systemd","capabilities":["SYS_ADMIN"]}` |
  | `CAP:SYS_ADMIN` | `{"lab":"sys-admin","capabilities":["SYS_ADMIN"]}` |
  | `CAP:NET_ADMIN` | `{"lab":"net-admin","capabilities":["NET_ADMIN"]}` |
  | `CAP:NET_ADMIN+SYS_ADMIN` | `{"lab":"net-lab","capabilities":["NET_ADMIN","SYS_ADMIN"]}` |

- **Exercises.** 2 or 3 per lesson (at least 1). Order them as they appear in `lesson.md`. Ids are lowercase kebab-case.
- **Hints.** 2 or 3, from gentle to nearly the answer. Inline code in backticks.
- **`prerequisites`.** Only cross-module ids that really matter; leave it empty otherwise.
- **`timeoutSeconds`.** 10 is typical; up to 60 for slow checks.

### lesson.md: the supported Markdown subset

- `# Title` exactly once, as the first line, matching the manifest title.
- `##` to `####` headings, paragraphs, `-`/`1.` lists (two levels deep at most), pipe tables, `---` rules.
- Callouts: `> [!NOTE]`, `> [!TIP]`, `> [!WARNING]`, `> [!LIMITATION]` (use the last for "what this environment can't show").
- Exercise cards: a line containing only `::exercise[<exercise-id>]`, once per exercise, in manifest order, placed right after the text that teaches what the exercise needs.
- No raw HTML and no images.
- Code fences:
  - ```` ```console verify=output ```` is a real transcript. Lines starting with `$ ` are commands; everything else is output. The block is run by `verify-content` in a **fresh interactive login shell in `~`**, on a container already in the lesson's starting state (reset.sh plus every setup.sh), as the learner. State carries between the commands of *one* block, not between blocks. Every command must exit 0, except that ```` ```console verify=output exit=N ```` lets the **last** command exit N. stderr is part of the output.
  - ```` ```console ```` without `verify=output` checks exit codes only. Avoid it: if you show output, verify it.
  - ```` ```bash ```` shows commands without output. Use it for anything whose output varies, and for illustrative scripts.
  - ```` ```text ```` is file contents and config snippets (Copy only).
  - There's no root prompt: show root commands with `sudo`.

### Tone and structure

- Address the learner as "you"; be warm, direct and precise. Use British spelling, as the existing lessons do ("practise", "colour", "behaviour").
- Structure:
  1. a short motivating intro;
  2. `##` sections that each teach one idea with a real example;
  3. exercises placed right after the text that teaches them;
  4. `## What you learned` with 3–5 bullets.
- 8 to 20 minutes of reading and doing. Teach the *why*, not just the *how*: what the kernel or the system is actually doing. Mention the common mistake and how to recognise it.
- Explain each option the first time you use it.

## 3. Scripts

Every script starts with a strict-mode line, which the validator enforces:

- `setup.sh`, `solution.sh`, `reset.sh`: `set -euo pipefail`
- `check.sh`: `set -uo pipefail` (check scripts control their own exit codes)

Then, usually: `source /usr/local/lib/linuxcourse/checklib.sh`.

### checklib.sh helpers

| Helper | Meaning |
|---|---|
| `make_workspace <slug>` | creates `/home/learner/lessons/<slug>`, owned by the learner (use it in every setup) |
| `pass "msg"` / `fail "msg"` | print the message and exit 0 / 1 |
| `terminal_is_open`, `terminal_is_in <dir>`, `terminal_cwds` | the learner's terminal shell (bash started with `LINUXCOURSE_TERMINAL=1`) |
| `simulate_terminal_in <dir>` | **for solutions only**: makes a background shell that looks like a terminal sitting in `<dir>` |
| `end_terminal_sessions` | used by Reset Lesson |
| `pretty_path <path>` | abbreviates `/home/learner` to `~` |
| `$LEARNER`, `$LEARNER_HOME` | `learner`, `/home/learner` |

Scripts also receive `LESSON_ID`, `EXERCISE_ID`, `LEARNER_HOME` and `WORKSPACE` (`/home/learner/lessons/<slug>`).

### Rules that come from real failures

1. **Self-contained exercises.** Each exercise's `setup.sh` must create everything that exercise needs, and must be idempotent (safe to run twice). The negative test runs *only* that exercise's setup on a fresh container.
2. **Workspace.** Work in `~/lessons/<slug>/`. Reset Lesson deletes that folder and reruns all setups. **Any change outside the workspace must be undone by `reset.sh`**, otherwise the reset-round-trip test fails. Typical examples are users, groups, files in `/etc`, installed packages, cron jobs, running daemons, systemd units and sysctls.
3. **Root can't read the learner's processes' `/proc/<pid>/environ` or `cwd`** (no `CAP_SYS_PTRACE` in Docker). Use the checklib helpers, which inspect as the learner, or `runuser -u learner -- …`.
4. **`pipefail` and early-exiting readers.** `cmd | grep -q x` or `| head -1` can kill `cmd` with SIGPIPE and fail the pipeline under `pipefail`. Use `grep … >/dev/null`, or `awk` that reads everything.
5. **Learner home.** Solutions run as `learner` via `docker exec` with `/home/learner` as the working directory. Use absolute paths.
6. **Checks print one friendly sentence.** The first line of stdout is shown to the learner:
   - on failure, say what state you observed and nudge, without giving away the answer ("~/notes exists but is a file, not a directory");
   - on a pass, confirm briefly and add a nugget of insight if you can;
   - never print stack traces or raw command errors.
7. **Terminal-state exercises** ("make X your current directory", "leave a process running") need a solution that simulates the terminal with `simulate_terminal_in` or a background process. Background processes started by a solution must survive the end of `docker exec`: use `setsid … &` with stdin and stdout redirected.
8. **Randomise** where copying an answer would be too easy, for example a value generated by setup and recorded in a root-only file under `/var/lib/linuxcourse/`.
9. **Daemons in standard labs.** There's no systemd, so start daemons directly (`sudo nginx`, `sudo dnsmasq …`) and stop them in `reset.sh`. In the `systemd` lab, use `systemctl`.
10. **System-wide names are shared by every lesson** (the learner has one container). Practice users, groups, units, cron entries and sudoers drop-ins must have names unique to your module; a module-specific prefix is safest, for example `sg-alice` for shell-scripting. Names already taken:
    - **permissions:** user `visitor`, group `crew`.
    - **shell-environment:** tmux sessions `work`, `lab` and `demo`; records under `/var/lib/linuxcourse/shell-environment/`.
    - **system-tour:** records under `/var/lib/linuxcourse/system-tour-*`.
    - **users-and-groups:** users `alice`, `bob`, `carol` and group `devs` (unprefixed; don't reuse), `/srv/acls`, `/srv/switch-users`, `/etc/security/pwquality.conf.d/00-course-dictcheck.conf`.
    - **package-management:** everything prefixed `pm-` (`pm-greet`, `pm-motd`, `/srv/pm-repo`, `/opt/pm-banner`, `pm-repo.sources`, `pm-archive-keyring.gpg`).
    - **processes:** records under `/var/lib/linuxcourse/processes-*`; process names `cruncher`, `nap`.
    - **systemd:** units `sd-*` (services, `sd-backup.timer`, `sd-stack.target`), `/usr/local/bin/sd-whisper`, `/usr/lib/systemd/system/sd-greeter.service`, `/etc/nginx/conf.d/sd-status.conf`, `/etc/cron.d/sd-*`, records `/var/lib/linuxcourse/systemd-*`.
    - **hardware:** `/etc/udev/rules.d/99-hw-*.rules`.
    - **network-services:** nginx files `ns-site`, `ns-proxy`, `ns-tls` (sites-available/enabled), `/etc/nginx/conf.d/ns-proxy-demo.conf`, `/var/www/ns-*`, `/var/log/nginx/ns-site.*`, alias `ns-helpdesk`, `/run/ns-forwarder.pid`; ports 8180, 8280, 8281, 8443, 9280, 9299, 127.0.0.1:5353 and 127.0.0.2:53.
    - **network-tools:** backups under `~/.local/state/linuxcourse/network-tools/`.
    - **networking-fundamentals:** `/etc/systemd/network/50-nf-lab.network`, records under `/var/lib/linuxcourse/networking-fundamentals/`. Its sockets `reset.sh` kills every `nc` and `socat` in the container, so don't rely on those surviving another lesson's reset.
    - **logs:** `/etc/rsyslog.d/10-logs-course.conf` and the course drop-ins, `/var/lib/linuxcourse/logs-analysis/`.
    - **security:** users `sec-*`; `/etc/sudoers.d/sec-team`, `sec-gus`; `/srv/sec-dropbox`, `/usr/local/bin/sec-*`; `/var/tmp/.font-cache`, `.X11-lock`, `.pulse-cookie`; `/var/lib/linuxcourse/security-*`; nft table `inet sec_fw`; `/etc/apparmor.d/usr.local.bin.sec-report`; `/etc/apt/apt.conf.d/20auto-upgrades`; sshd drop-ins `10-sec-hardening.conf`, `20-sec-allow.conf`, `50-cloud-init.conf`. Its resets are broad: they remove every `sshd_config.d/*.conf`, every nft table except `ip nat`, kill `rsyslogd`/`sshd`, and empty auth/syslog/wtmp/btmp/lastlog.
    - **process-internals:** process names `pi-*` (spawner, listener, keeper, worker, reserve, sharer, twin, roamer, nightjob); records `/var/lib/linuxcourse/pi-*`.
    - **namespaces-and-cgroups:** cgroups `nc-*` (including `nc-init`, which holds the container's processes after `cgroup-create`), hostnames `nc-*`, records `/var/lib/linuxcourse/namespaces-and-cgroups/`, `sleep` durations 1234–1236, 5000–5999 and 7000–7999.
    - **building-and-debugging:** records `/var/lib/linuxcourse/bd-*`.
    - **performance:** process names `pf-*`, records `/var/lib/linuxcourse/pf-*`, `/etc/pf-strace-cfg-*`, a random 127.0.0.1 port in 20000–29999.
    - **advanced-networking:** namespaces, links, bridges and nft tables `an-*`/`an_*`, `/etc/netns/an-*`, `/tmp/an-*`, records `/var/lib/linuxcourse/advanced-networking/`, subnets 10.20–10.129.x.0/24 and 10.95–10.99.0.0/24. Its resets delete every `an-*` namespace, link and table and any root qdisc on `eth0`.
    - **kernel-and-boot:** prefix `kb-`: records `/var/lib/linuxcourse/kb-*`, `/usr/lib/sysctl.d/NN-kb-vendor.conf`, `/etc/sysctl.d/*kb-local.conf`, `/etc/kb-*.conf` (reserved).
    - **security-internals:** users `si-svc`, `si-dev`, `si-ops`, `si-deploy`; `/opt/si-*`, `/var/lib/si-spool`, `/var/log/si-app`, `/usr/local/bin/si-*`, `/etc/profile.d/si-env.sh`, `/etc/cron.d/si-rotate`, `/etc/sudoers.d/si-ops`, records `/var/lib/linuxcourse/si-*`.
    - **containers:** cgroups `ct-init`, `ct-box`, `ct-box-NNN`; hostnames `ct-*`; records `/var/lib/linuxcourse/containers/`; `sleep` durations 8801–8803. Its `by-hand` reset leaves `ct-init` alone while any `nc-*` cgroup exists.
    - Note: tmux panes inherit `LINUXCOURSE_TERMINAL=1`, so `terminal_is_in` treats tmux shells as terminals too.
11. **Package installs.** Exercises that install packages may use only the pre-downloaded `cowsay`, `sl`, `figlet` and `fortune-mod` (the image is offline-capable for those). Everything the curriculum needs is already installed.

## 4. Environment facts (observed in this image; rely on these)

- Ubuntu 24.04.5 LTS, bash 5.2.21, GNU coreutils, `awk` is **gawk** in this image (installing gawk takes over the `awk` alternative; stock Ubuntu uses mawk, and `mawk` is still installed), `vim` is the full build. Docker Desktop's Linux VM kernel is `7.0.x-linuxkit` on aarch64 (or x86_64 on Intel Macs), so never hard-code the architecture or kernel version in verified output.
- **Standard container:**
  - **Capabilities:** Docker's default 14. There's no `SYS_ADMIN`, `NET_ADMIN`, `SYS_PTRACE`, `SYS_NICE`, `SYS_TIME`, `SYSLOG` or `SYS_MODULE`.
  - **Masked or empty paths:** `/proc/interrupts` (bound to `/dev/null`), `/sys/firmware`. `/sys/fs/cgroup` is read-only.
  - **Kernel log:** `dmesg` fails with EPERM.
  - **Disks:** no loop devices, so filesystem images can be created and inspected but not mounted.
  - **Tracing:** `perf_event_paranoid=2`, no Yama (ptrace between same-UID processes works).
  - **Pings:** ICMP pings work unprivileged.
  - **Hardware view:** `lspci` shows an Apple host bridge plus virtio devices, `lsusb` shows root hubs, `lshw` works, `dmidecode` finds no DMI table, `sensors` finds none, and interrupt counters are in `/proc/stat` (`intr`) and `/sys/kernel/irq/`.
- **`limits` lab:** `--memory 256m --cpus 0.5 --pids-limit 64`.
- **`sys-admin` lab (+ limits):**
  - `unshare` works, including user, PID, mount and UTS namespaces;
  - `mount -t tmpfs` and bind mounts work;
  - `/sys/fs/cgroup` can be remounted rw and child cgroups created;
  - there are no loop devices.
- **`systemd` lab:** systemd is PID 1 (`systemctl is-system-running` reports `running`), `journalctl`, `timedatectl` and `systemd-analyze` work, cron and rsyslog are active, and nginx, dnsmasq, postfix and ssh are installed but disabled.
- **`net`, `net-admin` and `net-lab` labs:** the learner container shares a private network with a container reachable as `peer` (hostname `peer`). The peer serves:
  - SSH on 22 (the user `learner` with password `learner` exists there too);
  - nginx on 80 (`/`, `/status`, `/secret` returns 403, `/old-page` returns 301 to `/index.html`, access log in combined format);
  - DNS for the zone `course.test` (`www`/`peer` A records, `mail` CNAME to `www`, an MX for `course.test`, and a TXT record), queried as `dig @peer …`.

  Checks run in the learner container, not on the peer. `net-admin` adds `NET_ADMIN` (nftables and ufw work). `net-lab` adds `NET_ADMIN` and `SYS_ADMIN` (`ip netns`, veth and bridges).
- The learner has passwordless `sudo`, and the learner's password is `learner`.
- The app's terminal and the verifier's console shells set `USER=learner` and `LOGNAME=learner`, as a login would.

- **`udevadm test` run as root has side effects** in udev 255: it creates `/dev` nodes and links and writes `/run/udev/data`. Run it as the learner in checks, and teach learners to run it without `sudo` (see `advanced/hardware/udev`).

- **systemd lab facts:** `atd` is enabled; `ssh.socket` listens on 22 while `ssh.service` is disabled; `systemd-detect-virt` prints `docker`; the default target is `graphical.target`; `docker exec` shells run in `init.scope`; the clock can't be set (`date -s`, `timedatectl set-time`, `set-ntp` all fail) but `timedatectl set-timezone` works (and doesn't update `/etc/timezone`); there's no `anacron`, no RTC, no `hwclock`; no `language-pack-*`, so messages stay English.
- **Shared systemd lab:** systemd and logs/journalctl share the lab; a learner who skips Reset may carry over masked postfix or a changed time zone. Don't assume pristine service state beyond what your setup establishes.

- **Reset in labs recreates the container.** For every non-standard lab, Reset Lesson tears down and recreates the lab container and its peer (`ContainerService.resetLesson`), so anything outside the home volume, including `/var/lib/linuxcourse/` records, is gone. The verifier's reset step runs on a scratch container without recreating it, so setups must still clean up after themselves. Keep backups that must survive a reset in the home volume (see `advanced/network-tools`).
- **Peer facts:** the peer's SSH host keys equal the learner container's `/etc/ssh/ssh_host_*` (same image). Non-interactive password SSH works with `SSH_ASKPASS` plus `SSH_ASKPASS_REQUIRE=force` (no `sshpass`/`expect`). `tcpdump` needs `sudo` and writes files owned by `tcpdump`. `nc -z` prints "succeeded" on stderr even without `-v` in non-tty contexts.

- **More image facts:** `python3` is installed (a dependency of postfix, rsync, fio and ufw). `ip_unprivileged_port_start` is 0, so ports below 1024 aren't root-only. There's no `/etc/mailname` and Postfix's `myhostname` is `localhost`. Postfix creates its `public/pickup` FIFO only on its first start; until then `mail` warns `unable to look up public/pickup`.

- **Networking tools:** `ipcalc` 0.51 doesn't print canonical (RFC 5952) IPv6; use Python's `ipaddress`. netplan, systemd-resolved and NetworkManager aren't installed, and Python has no YAML module. The container's `eth0` has IPv6 disabled. The learner can't read `/var/log/journal` without `sudo` (not in `adm`/`systemd-journal`).

- **Firewall trap:** `nft flush ruleset` (and loading the packaged `/etc/nftables.conf`, which starts with it) deletes Docker's `table ip nat`, after which `peer` no longer resolves. Save and restore that table if you flush. ufw works with NET_ADMIN (iptables-nft).
- **Login records:** no `/run/utmp` (`who`/`w` show nobody); sshd writes wtmp/lastlog only for sessions with a tty; `faillog` is empty and `pam_faillock` isn't in `common-auth`. `sshd -t`/`-T` need `/run/sshd`. sshd keeps the first value per keyword, APT the last. `usermod -L` doesn't block SSH key logins; `-e 1` does. `aa-status` says `apparmor not present.`, but `apparmor_parser -Q -K` checks syntax. The peer reaches the learner container as `linuxcourse`.

- **Kernel facts:** `vm.overcommit_memory` is 1 on this kernel; `dmesg_restrict` is 1; no Yama; no `/proc/sched_debug` or `/sys/kernel/debug`; `RLIMIT_NICE` is 0, so `SCHED_IDLE` can't be left without CAP_SYS_NICE.

- **Namespaces:** `sudo lsns` fails with `Unsupported ioctl NS_GET_USERNS` (use plain `lsns`). `unshare --mount-proc` inside a user namespace fails (Docker's masked `/proc` paths); `sudo unshare --pid --fork --mount-proc` works in the sys-admin lab. Root can't `nsenter` a learner-owned process (`Invalid argument`). To enable cgroup controllers in the sys-admin lab, first move every process into a leaf (e.g. `nc-init`), then enable `memory` before `cpu`/`pids`. `mount -o remount,ro` of `/sys/fs/cgroup` says busy; `remount,ro,bind` works. New network namespaces show tunnel devices (`tunl0`, `gre0`, …).

- **Toolchain:** gcc 13.3, make 4.3, gdb 15.1, valgrind 3.22, binutils 2.42; `gcc -static` and ASan work. `core_pattern` is `core` (VM-wide, read-only); `ulimit -c` soft 0, hard unlimited, so cores appear after `ulimit -c unlimited`. gdb warns it can't disable ASLR (seccomp blocks `personality`), and `DEBUGINFOD_URLS` is set (empty it to avoid the prompt). `gdb -p` on your own process works; root can't attach to other users' processes.

- **Tracing limits:** Docker's default seccomp profile blocks `perf_event_open`, `bpf` and `io_uring_setup` with EPERM, even for root, before `perf_event_paranoid` is consulted. `fio --direct=1` works on overlayfs. sysstat's collector is off, so `sar` has no history (live `sar -u 1 3` works). The limits lab's cgroup counters persist across verifier resets; record baselines in setup.

- **net-lab facts:** new netns inherit `ip_forward=1` from the VM. `/proc/sys` is read-only; `ip netns exec NS sh -c 'mount -o remount,rw /proc/sys && sysctl -w …'` works. On a read-only `/proc/sys`, `sysctl -w` prints "ignoring: Read-only file system" but exits 0, so read the value back. qdiscs available: netem, tbf, htb, prio, sfq, hfsc, pfifo, bfifo, drr, ingress, clsact (no fq_codel, codel, fq, red, cake). Docker's 127.0.0.11 is unreachable inside a new netns; use `/etc/netns/NS/resolv.conf`. `tc -j` reports `rate` in bytes/s and `delay` in seconds. No `conntrack` tool; use `/proc/net/nf_conntrack`.

- **sysctl:** no parameter is writable in the standard lab, not even `net.*` (`/proc/sys` is read-only). `sysctl -p` exits 1. `mount` inside a chroot needs CAP_SYS_ADMIN; BusyBox `mount` re-executes itself via `/proc/self/exe`.

- **Container-building facts:** `pivot_root` is blocked by Docker's seccomp profile even with SYS_ADMIN (use `chroot` in a private mount namespace). An overlay `upperdir` works on the home volume and on tmpfs, not on the container's own overlay root. `busybox --install -s` must run inside the chroot. PID 1 of a child PID namespace ignores SIGTERM from outside. `pkill -x sleep` also kills the container's own `sleep infinity`, which ends the container — match on full command lines instead. Scratch containers without the home volume behave differently; mirror `DockerCommands` exactly.

## 5. Verifying your lessons

Run the verifier from the repository root (Docker Desktop must be running):

```bash
scripts/verify-content.sh --allow-labs --lesson <module>.<slug>
scripts/verify-content.sh --allow-labs --module <module>
```

- Structural problems are listed first.
- The table shows, per exercise, *Fresh→fail*, *Solved→pass* and *Reset→fail*, and *runs* for each console block.
- Fix until the run ends with `✔ verify-content: 0 failures`.
- The verifier creates and removes its own labelled containers; never run `docker rm`, `docker volume rm` or `prune` yourself.
- To explore interactively, start a throwaway container labelled with your own run tag, and remove only that container afterwards:

  ```bash
  docker run -d --rm --name lc-scratch-<you> --label com.linuxcourse.managed=true --label com.linuxcourse.role=scratch linuxcourse/course:<tag> && docker exec -it -u learner -e USER=learner -e LOGNAME=learner lc-scratch-<you> bash -l
  ```

  Get the image tag from `docker image ls linuxcourse/course`, and use the newest one.

## 6. Done means

- Every lesson of your module exists, follows this guide, and passes `verify-content --module <module>` with 0 failures.
- Each lesson's `sources` lists the primary references you actually used.
- Your final report lists:
  - the lessons and exercises you wrote;
  - the exact final verifier summary line;
  - anything you couldn't do or had to simplify, and why;
  - any request for packages, checklib helpers or curriculum changes.

## 7. Possible image improvements (not applied)

The course is verified against the current image (`linuxcourse/course:a1797b84e23c`). Each item below would make some lesson text untrue as written (for example `password-policy`'s note that cracklib is missing, or `package-management`'s `no-recommends` exercise, which relies on `fortunes-min` not being cached). Apply an item only together with its lesson edits, then re-verify the affected modules.

- **checklib helpers** for grading learner scripts (`run_as_learner`, `require_bash_script`), from shell-scripting's repeated block. Until then, keep helpers inline.
- **Install** `cracklib-runtime` (users-and-groups: pwquality's dictcheck needs its word list; then the `00-course-dictcheck.conf` workaround in `password-policy/quality-rules` can go).
- **checklib `peer_run`** (run a command on the peer as learner over password SSH), copied in three network-tools checks.
- **Run `postfix start && postfix stop` once at build time** so the pickup FIFO exists (then network-services' mail setups can drop their workaround).
- **Optional pre-downloads:** `unattended-upgrades` (security), `python3-yaml` or `netplan.io` (networking-fundamentals).
- **Install** `util-linux-extra` for `fincore` (process-internals' `hot-and-cold` check could drop its inline mincore helper).
- **Install** `conntrack` (advanced-networking).
- **Pre-download** `plocate` (filesystem: real `updatedb` and `locate`) and `fortunes-min` (package-management: a plain `apt install fortune-mod` offline).
- **Package lists:** a learner who runs `sudo apt update` with network refreshes them. If a cached package then gets a newer version, the offline installs need network. Lessons should say so where it matters.
- **PATH:** it stays Docker's default (no `/usr/games`): the terminal is a `docker exec` login shell that doesn't go through PAM's `/etc/environment`. Teach this as it is.
