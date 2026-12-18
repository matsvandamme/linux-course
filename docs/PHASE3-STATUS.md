# Phase 3 status (2026-12-18): course content

All 29 modules and 148 lessons in `docs/CURRICULUM.md` are written and verified in the course container (`linuxcourse/course:a1797b84e23c`, Ubuntu 24.04, Docker Desktop 4.103.0, VM kernel 7.0.14-linuxkit, Apple silicon).

## Evidence

| Check | Result |
|---|---|
| `scripts/verify-content.sh --strict --allow-labs` (whole course, one run) | `✔ Content valid: 148 lesson(s), 379 exercise(s).` and `✔ verify-content: 0 failures`, in 13 min 37 s. Every one of the 379 exercises shows Fresh→fail, Solved→pass, Reset→fail, all 862 verified console blocks ran, and nothing was skipped. |
| Per-module runs | Each module was also verified on its own by its author and again by me, with 0 failures. |
| `xcodebuild … clean build` | `** BUILD SUCCEEDED **`, no `: warning:` or `: error:` lines. |
| `xcodebuild … test` | `** TEST SUCCEEDED **`: CourseKit 79, ContainerKit 45, ProgressKit 10, DesignSystem 7. `ShippedContentTests` is now **strict**: every planned lesson must exist and be valid, and all 148 must load. |
| `scripts/lint-design-tokens.sh` | `✔ No raw sizes or colours in App/` |
| App lab path, by hand | In the app, `systemd.managing-services`: the consent sheet named SYS_ADMIN; after allowing it, `linuxcourse-lab-systemd` started and the terminal connected inside it (`systemctl is-system-running` → `running`, PID 1 `systemd`). `reload-nginx` passed via ⌘↩. Reset Lesson recreated the lab container (new container ID), kept progress, and Check then failed with the expected message. Run pasted commands without executing them. Opening a Shell basics lesson removed the lab container and moved the terminal back to the standard container (PID 1 `tini`). |
| Docker hygiene | After the runs, the only labelled resources left are the app's own `linuxcourse-learner` container and `linuxcourse-home` volume. No unlabelled resources were created or touched. |

## What each level contains

Lessons were researched against primary sources (man7.org and Ubuntu man pages, kernel.org documentation, RFCs, project manuals such as nginx.org and the OCI specs) and every fact was confirmed in the container. Each `lesson.json` lists only the sources its author actually read. Where the container hides something (no real disks, no AppArmor, no `dmesg`, read-only `/proc/sys`, Docker's seccomp profile), lessons say so in a `[!LIMITATION]` callout and teach from what is visible. No output is invented.

| Level | Modules (lessons / exercises) | Totals |
|---|---|---|
| Beginner | Shell basics (5/11), Getting to know your system (4/9), The filesystem (5/14), Files and text (6/18), Permissions (5/14) | 25 lessons, 66 exercises |
| Intermediate | Processes (5/13), Pipes and redirection (5/14), Regular expressions and text processing (5/12), Archives, compression and backups (4/11), Package management (5/12), Users and groups (7/21), Shell environment (5/10), Shell scripting (6/18) | 42 lessons, 111 exercises |
| Advanced | systemd and services (6/17), Logs (4/8), Linux and hardware (7/14), Storage (6/16), Networking fundamentals (5/12), Network tools and troubleshooting (5/15), Network services (5/14), Security hardening (6/16) | 44 lessons, 112 exercises |
| Expert | Processes and memory internals (5/10), Namespaces and cgroups (5/12), Performance and tracing (5/12), Building and debugging software (5/12), Kernel and boot basics (4/10), Advanced networking (4/12), Security internals (4/12), Containers from first principles (5/10) | 37 lessons, 90 exercises |

Labs used: standard 117 lessons, `net` 10, `systemd` 7, `sys-admin` 5, `limits` 4, `net-lab` 4, `net-admin` 1. Every capability a lab needs is listed in its lesson's manifest, and the app shows it before starting the lab. Nothing uses `--privileged`.

## Decisions and deviations

- **One curriculum change.** `containers.images-and-layers` moved from STD to `CAP:SYS_ADMIN`, so that it can mount a real overlay and show copy-up and whiteouts instead of only describing them. `docs/curriculum.yaml.txt` and `docs/CURRICULUM.md` are updated; `course.json` is unchanged.
- **The image was not rebuilt.** Authors suggested packages such as `plocate`, `cracklib-runtime`, `conntrack` and `util-linux-extra`. Each one would make some lesson's text untrue (for example the `no-recommends` exercise relies on `fortunes-min` not being cached). They are listed in `docs/AUTHORING.md` §7 as follow-ups to apply together with their lesson edits.
- **Scheduler content.** The curriculum line says CFS; the lesson teaches CFS's model and that EEVDF replaced its task-picking logic in Linux 6.6, which is what this 7.0 kernel runs.

## Known limitations

- **Tested on Apple silicon only.** The hardware lessons and some Expert lessons depend on Docker Desktop's VM (virtio devices, a disk named `vda`, the VM's `core_pattern`). Checks fail with a clear message if the VM looks different, but an Intel Mac or a non-default Docker Desktop VM hasn't been tried.
- **Lessons share one container.** Each lesson's `reset.sh` restores what that lesson changed, but some resets are broad (for example the security lessons remove every `sshd_config.d` drop-in and every nft table except Docker's). Where one lesson's leftovers can affect another, the checks tell the learner to use Reset Lesson. `docs/AUTHORING.md` rule 10 lists every module's reserved names.
- **Terminal cosmetics after a lab switch.** After Reset Lesson the reconnected prompt is printed on the same line as the old one, and when the terminal moves between containers the previous session's scrollback stays visible. Both are cosmetic; the session itself is correct.
- **Timing under load.** A few checks time network round-trips, valgrind runs or CPU throttling. They use generous timeouts and passed in every final run, but a heavily loaded Mac could make one of them slow enough to fail. Running the check again resolves it.
