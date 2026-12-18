# Architecture

Status: **Phase 1 approved** (the user's "work independently", 2026-12-18). Phase 2 changes are marked *Phase 2 change*.

## 1. Overview

LinuxCourse is a native macOS 26 SwiftUI app. It renders bundled lessons and runs a real Linux shell in a Docker container that the app manages. Exercises are graded by check scripts that run inside that container. Progress is stored locally with SwiftData.

```
┌──────────────────────── LinuxCourse.app (one app target) ─────────────────────────┐
│  SwiftUI views (App/)  ── observe ──▶  AppModel (@MainActor @Observable)          │
│        │                                   │            │             │           │
│        ▼                                   ▼            ▼             ▼           │
│   DesignSystem      CourseKit (content, Markdown, highlighter)  ProgressStore     │
│                                            │                   (SwiftData)       │
│                                            ▼                                      │
│                    ContainerKit: ContainerService (actor) ── ProcessRunning ──┐   │
│   TerminalPane (SwiftTerm LocalProcessTerminalView) ── docker exec -it ───────┤   │
└───────────────────────────────────────────────────────────────────────────────┼───┘
                                                                                ▼
                                               docker CLI ─▶ Docker engine (VM)
                                               image  linuxcourse/course:<hash>
                                               container linuxcourse-learner (+ labs)
                                               volume linuxcourse-home
```

## 2. Repository layout and module boundaries

The brief asks for one app target and a separate `DesignSystem` module. Both are satisfied by one app target plus **a local Swift package** with library targets. Library targets are SPM modules, not extra app targets, and they give us hard boundaries and fast `swift test` runs.

```
linux-course/
├── LinuxCourse.xcodeproj           scheme: LinuxCourse
├── App/                            app target (SwiftUI, SwiftTerm, SwiftData container)
│   ├── LinuxCourseApp.swift        scenes, commands (menus and shortcuts)
│   ├── AppModel/                   AppModel, navigation state, setup state machine
│   ├── Onboarding/                 the three-step first-run flow and the setup screen
│   ├── Sidebar/ Lessons/ Lesson/   the three NavigationSplitView columns
│   ├── Exercises/ Dashboard/ Terminal/
│   ├── Progress/                   SwiftData @Model types and ProgressStore (see note below)
│   └── Assets.xcassets             AppIcon, level and terminal colour sets
├── Packages/LinuxCourseKit/
│   ├── Package.swift
│   ├── Sources/DesignSystem/       tokens, colour names, adaptive glass, ProgressRing
│   ├── Sources/CourseKit/          manifest models and parser, content validator,
│   │                               Markdown block parser, ShellHighlighter
│   ├── Sources/ContainerKit/       DockerLocator, ProcessRunning, ContainerService, labs
│   ├── Sources/ProgressKit/        ProgressSnapshot, ProgressSummary, StreakCalculator (pure logic)
│   ├── Sources/verify-content/     CLI executable using CourseKit and ContainerKit
│   └── Tests/…                     one test target per library (Swift Testing)
├── Content/                        bundled course content (folder reference)
├── Docker/                         Dockerfile, rootfs/ (check helper library) — the build context
├── scripts/                        verify-content.sh, lint-design-tokens.sh, generate-color-assets.swift,
│                                   render-icon.swift
└── docs/
```

Dependency rules, checked by the package graph:

| Module | May import | Must not import |
|---|---|---|
| DesignSystem | SwiftUI | anything else in the course code |
| CourseKit | Foundation | SwiftUI, AppKit, ContainerKit |
| ContainerKit | Foundation, CourseKit (models only) | SwiftUI, AppKit |
| ProgressKit | Foundation, SwiftData | ContainerKit |
| App | all of the above, SwiftTerm | — |

*Phase 2 change.* Two things live in the app target rather than the package. Both need Xcode-only tools that the Command Line Tools on the development machine lack:

- **The colour asset catalog.** It needs `actool`. DesignSystem refers to the colours by name, and `DesignSystemTests` read the catalog JSON directly to check contrast.
- **The SwiftData `@Model` types.** They need the SwiftData macro plugin. ProgressKit keeps the testable logic.

Because CourseKit and ContainerKit have no UI dependencies, `verify-content` can reuse the same parser, the same scripts and the same Docker code paths that the app uses.

**Dependencies**: SwiftTerm (SPM, pinned to an exact version recorded in `Package.resolved`) is the only third-party code, and only the app target links it. There is no Markdown library: CourseKit has a small block parser (§9.3).

## 3. Course image

**Base: `ubuntu:24.04` (noble), pinned by digest in the Dockerfile.**

- **Why 24.04 rather than 26.04.** Ubuntu 25.10 made `sudo-rs` the default `sudo` and `rust-coreutils` (uutils) the default coreutils. 26.04 LTS keeps both, except that `cp`, `mv` and `rm` stayed on GNU because of TOCTOU fixes that were still outstanding; those three move to uutils in 26.10. The Beginner and Intermediate levels lean on exact coreutils and sudo behaviour, and nearly every book, man page and syllabus describes GNU coreutils and classic sudo. 24.04 has GNU tools throughout, and its standard support runs to 2029. Sources: [Adopting sudo-rs by default in 25.10](https://discourse.ubuntu.com/t/adopting-sudo-rs-by-default-in-ubuntu-25-10/60583), [An update on rust-coreutils](https://discourse.ubuntu.com/t/an-update-on-rust-coreutils/80773), [OMG! Ubuntu on 26.10](https://www.omgubuntu.co.uk/2026/09/ubuntu-2610-rust-coreutils-complete). **(Open question Q1.)**
- Docker pulls the host's architecture (arm64 on Apple silicon). Lessons never hard-code an architecture: where `uname -m` appears, the lesson explains both values.

The Dockerfile does the following:

0. *Phase 2 change:* deletes the official image's `/etc/apt/apt.conf.d/docker-clean` hook before pre-downloading (step 3). The hook deletes cached `.deb` files after every dpkg run and `apt update`, which would break the offline package lessons ([docker-clean discussion](https://dev.classmethod.jp/articles/apt-get-magic-spell-in-docker/), [LP #1977560](https://lists.snapcraft.io/archives/foundations-bugs/2022-June/475665.html)).
1. Restores the documentation that the minimized image strips out. From 24.04, `unminimize` is a separate package, so this step runs `apt-get install -y unminimize && yes | unminimize`, then installs `man-db`. The minimized image excludes man pages through a dpkg `path-exclude` file and replaces `/usr/bin/man` with a notice script. Lesson 1.1.3 depends on this step, and the Phase 2 check is that `man ls` renders a real page. Sources: [Docker forum: unminimize moved to its own package in noble](https://forums.docker.com/t/unminimize-command-missing-from-nginx-debian-images/144140), [LP #1833124](https://bugs.launchpad.net/bugs/1833124), [LP #2092673](https://bugs.launchpad.net/ubuntu/+source/man-db/+bug/2092673).
2. Installs the tools the curriculum uses: `man-db`, `less`, `nano`, `vim-tiny`, `file`, `tree`, `psmisc`, `procps`, `sysstat`, `strace`, `ltrace`, `stress-ng`, `fio`, `iproute2`, `iputils-ping`, `dnsutils`, `netcat-openbsd`, `curl`, `openssh-client`, `rsync`, `nftables`, `rsyslog`, `logrotate`, `cron`, `shellcheck`, `ncdu`, `e2fsprogs`, `fdisk`, `cpio`, `busybox-static`, `libcap2-bin`, `jq`, `sudo` and `build-essential`, plus `systemd` and `systemd-sysv`, which are used only by the SYSD lab.
3. Pre-downloads (`apt-get install --download-only`) the packages that the package-management exercises install, and keeps `/var/lib/apt/lists`. `apt install` therefore works offline. (This deliberately breaks the usual "clean apt lists" image hygiene rule, because the lists are course material.)
4. Removes the image's default `ubuntu` user, which holds UID 1000 in 24.04 images ([LP #2064537](https://bugs.launchpad.net/cloud-images/+bug/2064537)), then creates the user `learner` (UID 1000, shell `/bin/bash`, home `/home/learner`) with passwordless sudo through `/etc/sudoers.d/learner`. The container runs as root for PID 1 only, and every interactive and solution `exec` runs as `learner`.
5. Sets the hostname-facing prompt to `learner@linuxcourse:~$` (the default bash PS1 plus `--hostname linuxcourse`).
6. Bakes in a small OCI image layout for lesson 4.4.4, under `/opt/course/oci/`, copied from a build stage.
7. Sets the labels `com.linuxcourse.managed=true` and `com.linuxcourse.image-version=<hash>` (they are also passed with `--label` at build time).
8. Uses `tini` as the entrypoint and `sleep infinity` as the default command, so `docker run` needs no `--init`. The systemd lab replaces the entrypoint with `/sbin/init`.
9. Copies `rootfs/usr/local/lib/linuxcourse/checklib.sh`, shared helpers for check, setup, reset and solution scripts: `terminal_is_in`, `end_terminal_sessions`, `make_workspace`, `pretty_path`, `pass`, `fail`. The library isn't secret; it contains no answers.

**Image tag:** `linuxcourse/course:<hash>`, where `<hash>` is the first 12 hex characters of the SHA-256 over the `Docker/` directory. *Phase 2 change:* it's computed at launch from the bundled `Docker/` folder (`ImageVersion.compute`), and `verify-content` computes it the same way from the repository. If the tag is missing, the app shows "Needs build". If an older `linuxcourse/course:*` tag exists, it shows "Update available" and offers a rebuild, which keeps the home volume.

## 4. Docker resources and safety

| Resource | Name | Labels |
|---|---|---|
| Image | `linuxcourse/course:<hash>` | `com.linuxcourse.managed=true` |
| Learner container | `linuxcourse-learner` | `managed=true`, `com.linuxcourse.role=learner` |
| Lab containers | `linuxcourse-lab-<lab-id>` | `managed=true`, `role=lab`, `com.linuxcourse.lab=<lab-id>` |
| Peer container (NET) | `linuxcourse-peer` | `managed=true`, `role=peer` |
| Home volume | `linuxcourse-home` | `managed=true` |
| Lab network (NET) | `linuxcourse-net` | `managed=true` |
| Scratch containers (verify-content only) | `linuxcourse-verify-<uuid>` | `managed=true`, `role=verify` |

Safety rules, enforced in `ContainerService` and covered by unit tests through the mock runner:

1. Every `docker run`, `volume create`, `network create` and `build` passes `--label com.linuxcourse.managed=true`.
2. **Every destructive or listing command filters on the label**: `ps -a --filter label=com.linuxcourse.managed=true`, `volume ls --filter label=…` and so on. Before `rm`, `volume rm` or `rmi`, the service first lists resources **by label** and only removes ids returned by that list. A name is never removed blindly, so a user's own container that happens to be called `linuxcourse-learner` is never touched. Instead the app reports a name conflict.
3. There is no `--privileged`, no `--pid=host`, no `--network=host` and no bind mount of `/var/run/docker.sock` or any host path.
4. The service never touches Docker settings, contexts or other images, and never runs `prune`. The engine is whatever the user's current Docker context points at.

### Standard learner container

```
docker run -d --name linuxcourse-learner --hostname linuxcourse \
  --label com.linuxcourse.managed=true --label com.linuxcourse.role=learner \
  --mount type=volume,src=linuxcourse-home,dst=/home/learner \
  --memory 1g --pids-limit 512 --cpus 2 \
  linuxcourse/course:<hash>
```

The container keeps Docker's default capability set: no `--cap-add`, and no `--cap-drop` beyond the defaults. That set is `CHOWN`, `DAC_OVERRIDE`, `FOWNER`, `FSETID`, `KILL`, `SETGID`, `SETUID`, `SETPCAP`, `NET_BIND_SERVICE`, `NET_RAW`, `SYS_CHROOT`, `MKNOD`, `AUDIT_WRITE` and `SETFCAP`, per the [Red Hat container security guide](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux_atomic_host/7/html/container_security_guide/linux_capabilities_and_seccomp) and the [CIS Docker benchmark](https://docs.datadoghq.com/security/default_rules/cis-docker-1.2.0-5.3). It notably lacks `SYS_NICE`, `SYS_TIME`, `SYSLOG`, `SYS_ADMIN`, `NET_ADMIN` and `SYS_PTRACE`. Lessons rely on exactly this set, and Phase 2 confirms it by decoding `CapEff` in the running container. `no-new-privileges` is **not** set, because it would break `sudo`.

## 5. Finding the Docker binary

`DockerLocator` checks these candidates **in order** and takes the first one that is an executable regular file (symlinks are resolved). `PATH` is never consulted.

1. `/usr/local/bin/docker` (the Docker Desktop symlink, Intel Homebrew)
2. `/opt/homebrew/bin/docker` (Apple-silicon Homebrew; **present on this machine**)
3. `/Applications/Docker.app/Contents/Resources/bin/docker` (Docker Desktop bundle)
4. `~/.docker/bin/docker` (Docker Desktop's "user" CLI install). This is an addition to the brief's list.
5. `~/.orbstack/bin/docker` (OrbStack). This is also an addition, for "another Docker engine".

Child processes get a **constructed** environment: `HOME`, `USER`, `LANG=C.UTF-8`, `DOCKER_CLI_HINTS=false`, and `PATH = <docker's dir>:/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin`. The `docker` CLI needs its own directory on `PATH` to find credential helpers (for example `docker-credential-desktop`) when it pulls the base image. Anything set by the user, such as `DOCKER_HOST`, is passed through unchanged.

## 6. ContainerKit API

### 6.1 Process runner (the test seam)

```swift
public struct ProcessRequest: Sendable, Hashable {
    public var executable: URL
    public var arguments: [String]
    public var environment: [String: String]
    public var standardInput: Data?          // scripts are piped in, never written into the container
    public var timeout: Duration?
}

public struct ProcessOutput: Sendable {
    public var exitCode: Int32
    public var standardOutput: Data
    public var standardError: Data
}

public enum ProcessLine: Sendable { case stdout(String), stderr(String) }

public protocol ProcessRunning: Sendable {
    /// Runs to completion. Throws `ProcessError.timedOut` / `.launchFailed`. Cancellation terminates the child.
    func run(_ request: ProcessRequest) async throws -> ProcessOutput
    /// Streams output line by line (docker build). The final element's exit code arrives via `ProcessStream.result`.
    func stream(_ request: ProcessRequest) -> ProcessStream
}
```

`FoundationProcessRunner` is a `final class … : Sendable` with no stored mutable state.

- It uses `Process` with `terminationHandler`, which resumes a `CheckedContinuation` exactly once, and reads the pipes with `FileHandle.bytes` in child tasks.
- It **never** calls `waitUntilExit()` or anything else that blocks.
- It implements timeouts with a task group that races against `Task.sleep(for:)`. On timeout or cancellation it sends `terminate()` (SIGTERM) and, after 2 seconds, `kill` (SIGKILL).

`MockProcessRunner` (in the test target) records requests and replays scripted `ProcessOutput`s, which lets tests assert on the exact `docker` argument vectors, including the label filters.

### 6.2 ContainerService

```swift
public actor ContainerService {
    public init(runner: any ProcessRunning, locator: DockerLocator, configuration: CourseContainerConfiguration)

    // Engine and image
    public func engineStatus() async -> EngineStatus          // .notInstalled | .daemonUnavailable(reason:) | .ready(version:)
    public func imageStatus() async throws -> ImageStatus     // .missing | .outdated(current:) | .ready
    public func buildImage() -> AsyncThrowingStream<BuildProgress, any Error>   // step n/total, message, log line

    // Learner environment
    public func startEnvironment() async throws -> ContainerSnapshot   // create the volume, then run or start the container; idempotent
    public func stopEnvironment() async throws
    public func state() async -> ContainerState               // .stopped | .starting | .ready | .unavailable(reason:)
    public nonisolated var stateUpdates: AsyncStream<ContainerState> { get }

    // Labs (§8)
    public func prepareLab(_ lab: LabRequirement) async throws -> ContainerSnapshot  // only after the user has approved the lab
    public func tearDownLab(_ labID: String) async throws

    // Exercises
    public func runSetup(_ exercise: Exercise, lesson: Lesson) async throws
    public func runCheck(_ exercise: Exercise, lesson: Lesson) async throws -> CheckResult
    public func resetLesson(_ lesson: Lesson) async throws
    public func resetEverything() async throws                 // rm the managed containers and volume, recreate

    // Terminal
    public func terminalLaunch(for target: ContainerSnapshot) -> TerminalLaunch   // executable, args, env (pure, no I/O)
}

public struct CheckResult: Sendable, Equatable {
    public enum Outcome: Sendable, Equatable { case passed, failed, errored }  // errored: timeout, or the container is gone
    public var outcome: Outcome
    public var message: String     // trimmed stdout, max 600 chars, or a friendly error
    public var duration: Duration
}
```

How the engine state is detected:

- `notInstalled`: no candidate binary exists.
- `daemonUnavailable`: `docker version --format '{{json .}}'` exits non-zero, or the JSON has no `Server` key. The reason is classified from stderr ("Cannot connect…" means Docker isn't running, "permission denied" means a socket permission problem) so the setup screen can show friendly copy. The raw stderr sits behind a "Details" disclosure.
- `ready`: the server answered, and its version is shown.

Build progress comes from `docker build --progress=plain …`. Step lines such as `#7 [4/12] RUN …` are parsed into a determinate value (`4/12`). Lines that don't match update only the log and the "current step" text. The progress bar never goes backwards.

`ContainerService` is an `actor` because it owns the shared mutable state (the cached state, the in-flight start operation and the lab registry). Concurrent `startEnvironment()` calls join the same in-flight task. The runner does the slow work off the actor, so the actor is never blocked.

## 7. Concurrency model

- **Language mode**: Swift 6 with complete strict concurrency, a hard zero-warning policy, and `SWIFT_TREAT_WARNINGS_AS_ERRORS=YES` in Release and CI builds.
- **App target**: `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (the Xcode 26 default) and Approachable Concurrency on. Views and `AppModel` are `@MainActor` by default, because they are UI state.
- **Package targets**: the default `nonisolated` isolation. CourseKit types are `Sendable` value types, `ContainerService` is an `actor`, and `ProgressStore` is `@MainActor` because SwiftData's `ModelContext` is used from the UI.
- Docker work is reached from the UI with `Task { await service.runCheck(…) }`. The actor hop guarantees it runs off the main actor. UI updates happen when the task resumes on the main actor. A task that may outlive its view is stored and cancelled in `onDisappear`/`.task` scope, and `.task(id:)` is preferred.
- Values cross isolation boundaries only as `Sendable` structs. There is no `@unchecked Sendable` and no `nonisolated(unsafe)`. The one exception is the SwiftTerm bridge (§10), whose delegate callbacks may arrive off the main thread and must be hopped onto it with `MainActor.assumeIsolated` only where the API guarantees the main thread, otherwise with `Task { @MainActor in … }`. Each such use gets a short comment documenting its invariant.

## 8. Lab profiles

A lesson manifest can declare `environment` (§9.2). The app maps it to a **lab**: a separate labelled container from the same image that **shares the `linuxcourse-home` volume**, so files persist. While the lesson is open, the terminal and checks target the lab. When the learner leaves the lesson, the lab is stopped. Reset lesson removes and recreates it.

| Lab id | Extra run options | Needs consent sheet |
|---|---|---|
| `standard` | none (this is the learner container) | no |
| `net` | the learner joins `linuxcourse-net`, plus `linuxcourse-peer` (same image, running `sshd` and a small web server, hostname `peer`) | no (no extra privileges), but an info banner says a second container is running |
| `limits` | `--memory 256m --cpus 0.5 --pids-limit 64` | no (stricter than standard) |
| `net-admin` | `net` plus `--cap-add NET_ADMIN` on the lab only | **yes** |
| `sys-admin` | `--cap-add SYS_ADMIN`, with `limits`. Docker's default seccomp profile only allows `unshare`, `setns`, `mount` and namespace-creating `clone` when the container has `CAP_SYS_ADMIN` ([Docker seccomp docs](https://docs.docker.com/engine/security/seccomp/)). Older docs exempted `unshare --user`, but Docker's own labs and other reports show EPERM for it too ([docker/labs seccomp](https://github.com/docker/labs/blob/master/security/seccomp/README.md), [Datadog Security Labs](https://securitylabs.datadoghq.com/articles/container-security-fundamentals-part-6)), so user namespaces don't remove the need. Phase 2 retests `unshare --user` on the installed engine | **yes** |
| `systemd` | systemd as PID 1: `--cgroupns=private --cap-add SYS_ADMIN --tmpfs /run --tmpfs /run/lock`, `STOPSIGNAL SIGRTMIN+3`, with `limits`. systemd needs a writable, delegated cgroup subtree ([systemd: Control Group APIs and Delegation](https://systemd.io/CGROUP_DELEGATION/)). Under cgroup v2, Docker mounts the container's `/sys/fs/cgroup` read-only, and the old v1 recipe (`-v /sys/fs/cgroup:/sys/fs/cgroup:ro`) doesn't work. Reported working setups add `SYS_ADMIN` so that systemd can mount cgroup2 itself, with no host bind mount and no `--privileged`. Hosts with AppArmor also need `apparmor=unconfined`; whether Docker Desktop's VM uses AppArmor will be checked in Phase 2 ([moby #5773](https://github.com/moby/moby/pull/5773), [systemd cgroup v2 container gist](https://gist.github.com/pinkeen/bba0a6790fec96d6c8de84bd824ad933), [LewisGaul/systemd-containers](https://github.com/LewisGaul/systemd-containers)) | **yes** (`SYS_ADMIN`) |

**Consent sheet**: before it creates a lab that adds capabilities, the app shows a sheet. The sheet names each capability in plain language (for example "NET_ADMIN lets this lab container change its own network and firewall settings. It can't affect your Mac or other containers.") and has **Allow for this lesson** (the default action) and **Not now** (Esc). Consent is stored per lesson and per capability set in SwiftData, and if a later content update changes the set, the app asks again. Without consent, the lesson still renders, and its exercises show "This exercise needs the lab environment" with a button that reopens the sheet.

## 9. Content format

### 9.1 Layout

```
Content/
├── course.json                       ordered levels → modules → lesson ids, module titles and SF Symbols
└── beginner/shell-basics/meet-the-shell/
    ├── lesson.json                   manifest
    ├── lesson.md                     prose
    ├── reset.sh                      optional: undo system-wide changes (runs as root)
    └── exercises/first-commands/
        ├── setup.sh                  optional: prepare the starting state (as root)
        ├── solution.sh               reference solution (as learner)
        └── check.sh                  grader (as root)
```

### 9.2 Lesson manifest (`lesson.json`)

```json
{
  "schemaVersion": 1,
  "id": "shell-basics.meet-the-shell",
  "title": "Meet the shell",
  "level": "beginner",
  "module": "shell-basics",
  "prerequisites": [],
  "estimatedMinutes": 10,
  "environment": { "lab": "standard", "capabilities": [] },
  "sources": [
    { "title": "bash(1), Ubuntu 24.04", "url": "https://manpages.ubuntu.com/manpages/noble/man1/bash.1.html" },
    { "title": "The Linux Command Line, 3rd ed., ch. 1-2", "url": "https://nostarch.com/linux-command-line-3e" }
  ],
  "exercises": [
    {
      "id": "first-commands",
      "title": "Leave a note",
      "prompt": "Create a file called `hello.txt` in your home directory.",
      "hints": ["Files can be created with `touch`.", "Try `touch ~/hello.txt`."],
      "setup": "exercises/first-commands/setup.sh",
      "solution": "exercises/first-commands/solution.sh",
      "check": "exercises/first-commands/check.sh",
      "timeoutSeconds": 10
    }
  ]
}
```

`CourseKit.ManifestParser` decodes this with `JSONDecoder` into `Sendable` structs and adds semantic validation. Parsing fails with a typed `ManifestError` (file, key path, reason) if:

- the schema version is unknown, or the id doesn't match its folder path;
- the level or module don't match its place in `course.json`;
- `estimatedMinutes` is outside 1…120;
- the exercise list is empty or has duplicate ids;
- `sources` is empty, or an entry has no title (a URL is optional for books, but required for web sources);
- `hints` is empty, or a timeout is outside 1…120 s;
- `capabilities` is set on a lab that can't hold them, or a capability is outside the allow-list (`NET_ADMIN`, `SYS_ADMIN`).

### 9.3 Markdown subset (`lesson.md`)

The block parser in CourseKit supports these blocks:

- ATX headings `#` to `####`; `#` is the lesson title and appears once;
- paragraphs;
- ordered and unordered lists (nested two deep);
- block quotes, plus callouts written `> [!NOTE]`, `> [!TIP]`, `> [!WARNING]` and `> [!LIMITATION]`; the last is the "this environment can't show…" callout;
- fenced code blocks;
- simple pipe tables;
- `---` rules;
- **exercise directives**: a line containing only `::exercise[first-commands]`, which places that exercise card at that point in the reading flow.

Inline formatting (emphasis, code spans and links) uses `AttributedString(markdown:options: .inlineOnlyPreservingWhitespace)`. Links open in the default browser, and relative links to other lesson ids (`lesson:shell-basics.navigation`) navigate within the app. The validator rejects any construct outside this subset, such as raw HTML, images or setext headings, so an unsupported block can never silently render wrong.

Code fence info strings decide how a block is highlighted and which buttons it gets:

| Info string | Meaning | Highlighting | Copy / Run in terminal |
|---|---|---|---|
| `console` | Transcript. Lines starting `$ ` are commands (`# ` for root), and the rest is real output | prompt, command, flags, strings, comments, variables, operators; output dimmed | copies and runs **commands only**, without prompts |
| `bash` / `sh` | A script or file contents | full shell grammar | the whole block |
| `text` / none | Plain file contents or config | none | Copy only |

*Phase 2 conventions for `console` blocks:*

- Only `$ ` starts a command. A root `# ` prompt isn't supported, because output such as a config file's comments would be mistaken for commands; root commands use `sudo`.
- A command that should fail uses the fence attribute `exit=N`, which applies to the block's last command.
- `verify-content` runs each block in a **fresh interactive login shell** (`bash -lic`) in `~`, on a container already in the lesson's starting state. State carries between commands within one block but not between blocks.
- Commands whose output varies (`date`, `man`) go in `bash` blocks, which show no output and so can't misrepresent it.

Fences may add `verify=output` (for example ```` ```console verify=output ````). `verify-content` then requires the real output to match exactly, after trimming trailing whitespace. Without it, the commands must still run and exit with the status the transcript implies (see §13).

### 9.4 ShellHighlighter

`ShellHighlighter.tokens(for: String, mode: .console | .script) -> [ShellToken]` returns tokens with `kind` (`prompt`, `command`, `flag`, `string`, `variable`, `comment`, `operator`, `output`, `plain`) and a `Range<String.Index>`. It's written by hand as a small state machine with no regular-expression library:

- **Command position**: the first word of a pipeline or list after `|`, `||`, `&&`, `;`, `$(`, a newline, or a keyword such as `sudo`, `then` or `do`.
- **Flags**: `-x`, `--long`, `--long=value`.
- **Strings**: `'…'` (literal), `"…"` with nested `$var` and `$(…)`, and `$'…'`.
- **Variables**: `$name`, `${…}`, `$1`, `$?`, `$@`.
- **Comments**: `#` at a word start, but not inside a string or `${#x}`.
- **Operators**: `| || && ; > >> < 2> &> <<`.
- **Line continuation**: `\` at the end of a line.
- **Here-docs**: the body is treated as a string up to its delimiter.

Mapping tokens to colours happens in DesignSystem (see DESIGN.md), keeping CourseKit UI-free. The tests cover each token kind, quoting edge cases, here-docs, multi-line continuations and console transcripts with root prompts.

## 10. Terminal

`TerminalPane` wraps SwiftTerm's `LocalProcessTerminalView` in an `NSViewRepresentable`. It starts this process:

```
<docker> exec -it -u learner -w /home/learner \
  -e TERM=xterm-256color -e COLORTERM=truecolor -e LINUXCOURSE_TERMINAL=1 \
  <target container> bash -l
```

with the environment from §5. SwiftTerm allocates the pty, so `-it` gets a real TTY and resizing works.

- **Restart**: when the shell exits, the pane shows an inline "Session ended" row with **Reconnect** (Return). The pane re-attaches automatically after an environment start, a reset, opening a lesson, or a switch to a lab.
- **Replacing a session**: SwiftTerm ignores `startProcess` until the previous process has been reaped, so `TerminalController` terminates the old `docker exec` and starts the new one from the old one's exit callback. That callback is not reported as "Session ended". Ending the `docker exec` client doesn't end the shell inside the container, so before each new session `ContainerService.endDetachedTerminalShells(in:)` sends SIGHUP to terminal shells started directly by `docker exec` (parent PID 0, `LINUXCOURSE_TERMINAL=1`). tmux panes and the terminals that checks simulate have a parent inside the container and are left alone.
- **"Run in terminal"**: sends the command text with **no newline**. If the shell has enabled bracketed-paste mode, the text is wrapped in `ESC[200~ … ESC[201~` so that multi-line commands are inserted, not executed. SwiftTerm tracks the mode. Bracketed paste is on by default from readline 8.1 / bash 5.1 (noble ships bash 5.2), except on terminals named `dumb` or unknown, which is why we set `TERM=xterm-256color` ([help-bash, Feb 2021](https://lists.gnu.org/archive/html/help-bash/2021-02/msg00011.html), [RH bug 1968143](https://bugzilla.redhat.com/show_bug.cgi?id=1968143)). As a second safeguard, embedded newlines are sent only inside a bracketed paste. If the mode is off (for example, the learner turned it off in `~/.inputrc`), "Run in terminal" works only for single-line commands. For a multi-line block it is replaced by "Copy" and a tooltip explaining why, so nothing ever runs without Return. Keyboard focus then moves to the terminal, so the learner presses Return to run it.
- **Theme**: the ANSI palette, foreground, background, cursor and selection colours come from DesignSystem tokens and are re-applied when the effective appearance changes (see DESIGN.md). The font is SF Mono at the terminal size token.
- **Cleanup**: when the window closes, the process is terminated. The container keeps running. The app stops `linuxcourse-learner` when it quits (`applicationWillTerminate` sends `docker stop`, waiting at most 3 s), so it doesn't use resources in the background.

## 11. Exercises, checks and starting state

### 11.1 Contract

| Script | Runs as | Working dir | Stdin | Pass/fail |
|---|---|---|---|---|
| `setup.sh` | root | `/` | the script itself | must exit 0, otherwise an environment error |
| `solution.sh` | learner | `/home/learner` | the script | must exit 0 (verify only) |
| `check.sh` | root | `/` | the script | **exit 0 = pass, anything else = fail.** Stdout is the message shown to the learner |
| `reset.sh` | root | `/` | the script | must exit 0 |

All scripts run through `docker exec -i -u <user> -w <dir> -e LESSON_ID -e EXERCISE_ID -e LEARNER_HOME=/home/learner <target> bash -s`, with the script piped on stdin. Scripts are **never copied into the container**, so a learner can't read the checker or the solution. Each script starts with `set -euo pipefail` (setup, solution and reset) or `set -uo pipefail` (check, which controls its own exit codes).

**Checks judge state, never typed text.** Some exercises are about the terminal itself, for example "make `/etc` your current directory". Their checks read the terminal shell's working directory with `terminal_is_in`. Their reference solutions use `simulate_terminal_in`, which starts a background shell carrying the same marker, so `verify-content` can prove them without a person at the keyboard. **Reset Lesson ends the terminal's shell** (`end_terminal_sessions`) and the app reconnects a fresh session. That way a shell left in the right place before the reset can't make a check pass afterwards.  A check may inspect files, permissions, users, packages, processes, sockets, units and `/proc`, including the interactive shell's working directory. It finds that shell as the process whose environment contains `LINUXCOURSE_TERMINAL=1` and reads it with `readlink /proc/<pid>/cwd`. A check **must not** read `~/.bash_history` or the terminal scrollback. The content validator enforces this by rejecting any check that mentions `bash_history`, `HISTFILE` or `fc -l`. When a check fails, its message describes the state it observed ("`~/notes` exists but is a file, not a directory"). It never reveals the solution.

### 11.2 Lifecycle in the app

1. When a lesson opens and its environment is ready, the app runs `setup.sh` for each exercise **that hasn't been passed** (setups must be idempotent). A setup failure shows the environment-error card state, not a fail.
2. **Check (⌘↩)** runs `check.sh` with the manifest timeout. `passed` is recorded in SwiftData and animates. `failed` shows the calm callout. `errored` (timeout, container gone) shows "Couldn't run the check" with **Start environment** or **Try again**.
3. Passing every exercise in a lesson marks the lesson complete.

### 11.3 "Starting state", "fresh container" and resets

- **Fresh container**: a new container from the current image with an **empty** home volume (verify-content uses a throwaway volume). Nothing else has been run in it.
- **Lesson starting state**: a fresh environment after running `reset.sh` (if present) and then every exercise's `setup.sh`, in manifest order.
- **Exercise isolation rule**: every exercise must be self-contained. Its `setup.sh` creates everything it needs, and it may only depend on artefacts from earlier exercises if it recreates them itself. That is what makes the strict negative test in §13 possible.
- **Workspace convention**: exercises work in `~/lessons/<lesson-slug>/` unless the topic is inherently system-wide (users, packages, `/etc`). System-wide changes must be undone by the lesson's `reset.sh`.
- **Reset lesson** (⇧⌘R, after confirmation) does the following:
  1. tears down and recreates the lesson's lab, if it has one;
  2. runs `reset.sh` as root;
  3. deletes `~/lessons/<lesson-slug>/`;
  4. runs every exercise's `setup.sh`;
  5. reconnects the terminal. Recorded progress is **kept**: Reset Lesson only resets the Linux environment, so an exercise passed earlier stays passed. The learner can re-check it at any time.

  verify-content proves this works (§13 step 5).
- **Reset everything** (⌥⇧⌘R, after a destructive confirmation) removes the labelled containers, the volume and the network (label-filtered, as in §4), recreates the learner container, and, if the learner ticks "Also clear my progress" (unticked by default), clears SwiftData progress.

## 12. Progress (ProgressKit, SwiftData)

```swift
@Model final class LessonProgress {
    @Attribute(.unique) var lessonID: String
    var firstOpenedAt: Date
    var lastOpenedAt: Date
    var completedAt: Date?
    var readingAnchor: String?          // id of the last heading scrolled past, for "Continue where you left off"
}

@Model final class ExerciseProgress {
    @Attribute(.unique) var key: String  // "<lessonID>/<exerciseID>"
    var lessonID: String
    var exerciseID: String
    var attempts: Int
    var hintsRevealed: Int
    var passedAt: Date?
}

@Model final class LabConsent {
    @Attribute(.unique) var key: String  // "<lessonID>/<sorted capabilities>"
    var grantedAt: Date
}
```

- *Phase 2 change:* there is no `ActivityDay` table. The streak is derived from `ExerciseProgress.passedAt`, so it can't drift out of sync.
- **Streak**: a day counts when at least one exercise was passed that day. The current streak is the run of consecutive days ending today, or ending yesterday if nothing has been passed yet today. `StreakCalculator` is a pure function of `[Date]` plus a `Calendar`, so it is unit-tested across time zones and daylight-saving changes.
- **"Continue where you left off"** opens the lesson with the most recent `lastOpenedAt` that isn't complete. If there is none, it opens the first lesson not yet completed in curriculum order.
- **Storage**: the store lives at `~/Library/Application Support/LinuxCourse/Progress.store`, set through `ModelConfiguration(url:)`. The app is not sandboxed, so the path is set explicitly. There is no CloudKit (no cloud sync, per scope).
- **Content updates**: progress rows for ids that no longer exist are kept but ignored.

## 13. Testing and verification

**Unit tests** use Swift Testing and run with `xcodebuild test -scheme LinuxCourse`. The scheme's test plan includes the package test targets.

| Suite | Covers |
|---|---|
| `ManifestParserTests` | valid manifests; every `ManifestError` case; unknown keys; id and path mismatch |
| `ContentValidatorTests` | runs against the real `Content/` folder: every lesson in `course.json` has `lesson.json` and `lesson.md`; every exercise has an existing `solution.sh` and `check.sh` (and `setup.sh` if declared); every prerequisite id exists and there are no cycles; every `::exercise[...]` directive matches a manifest exercise exactly once and vice versa; the Markdown subset is respected; no check reads shell history; every lesson has at least one source. Also fixture folders with deliberate faults |
| `ShellHighlighterTests` | token kinds and ranges for representative and edge-case inputs |
| `MarkdownBlockParserTests` | each supported block, directives, callouts, nesting limits |
| `ContainerServiceTests` | (with `MockProcessRunner`) locator order; engine detection from stdout/stderr fixtures; build progress parsing; the exact `run` arguments (labels, no `--privileged`); destructive operations list by label first and refuse unlabelled names; check outcome mapping, including the timeout → `errored` case; reset sequencing |
| `StreakCalculatorTests` | streak edge cases |

**`scripts/verify-content.sh`** runs `swift run --package-path Packages/LinuxCourseKit verify-content "$@"` and needs a running engine. For every lesson (or a filtered `--level` or `--lesson`), it does the following:

1. Builds or reuses the image.
2. Validates content (as in the unit test).
3. **Command check**: in a fresh scratch container (and the lesson's lab profile), runs every `console` command in document order, as learner. Commands must exit 0 unless the next line of the transcript is annotated with `# exit status: N` (needed for lessons that deliberately show errors). For `verify=output` blocks, the output must match.
4. **Negative check, per exercise**: a brand-new container with a throwaway volume, then `reset.sh` and that exercise's `setup.sh`, then `check.sh`, which **must fail**.
5. **Positive check and reset round trip, per lesson**: a fresh container brought to the lesson's starting state, then for each exercise `solution.sh`, which must exit 0, then `check.sh`, which **must pass**. Then the app's own Reset Lesson routine runs, and every `check.sh` must **fail** again.
6. Removes its scratch containers and volumes, by label and role `verify` only.
7. Prints a summary table (lesson, exercise, negative, positive, after-reset, duration) and exits non-zero on any failure.

## 14. Build settings

| Setting | Value |
|---|---|
| Project / scheme | `LinuxCourse.xcodeproj` / `LinuxCourse` |
| Deployment target | macOS 26.0 |
| SDK | latest in the installed Xcode |
| Language | Swift 6, complete strict concurrency |
| App Sandbox | **off** (needed to run `docker`); Hardened Runtime on |
| Default window | 1280×800; **minimum 1100×700** |
| Bundle id | `com.linuxcourse.LinuxCourse` (placeholder, please confirm) |

## 15. Environment findings on this Mac (from Phase 1 inspection)

| Check | Result | Impact |
|---|---|---|
| Xcode | **Not installed.** `xcode-select` points at the Command Line Tools, and no `Xcode*.app` was found | Phase 2 can't build or test the app until Xcode is installed (`xcodebuild` requires it). Swift 6.4.4 from the CLT can build and test the package targets |
| Docker CLI | `/opt/homebrew/bin/docker` | fine |
| Docker engine | **Not running / not installed**: no Docker Desktop, OrbStack or Colima app, and `/var/run/docker.sock` is missing | Phase 2 needs an engine for the image build, the terminal, screenshots and `verify-content`. The "Docker stopped → setup screen" acceptance test is easy to demonstrate now |
| macOS | 27.3 (build 26C62) | the app targets macOS 26 and runs here |

**Building and testing.** Build with `xcodebuild -scheme LinuxCourse -skipPackagePluginValidation build` (SwiftTerm ships a build plugin that Xcode must trust; see PHASE2-STATUS.md). `xcodebuild test` runs the package's four test targets through `LinuxCourse.xctestplan`. For Xcode to see a local package's test targets, the package folder is also referenced in the project. (Before Xcode was installed, app sources were type-checked in a scratch harness; that harness is no longer needed and has been removed.)

**Checks and the terminal.** `checklib.sh` inspects the learner's shells *as the learner*, through `runuser`, because without `CAP_SYS_PTRACE` root can't read another user's `/proc/<pid>/environ` or `cwd` (ENVIRONMENT-FINDINGS.md).

## 16. Claims to verify empirically in Phase 2

Results are in `docs/ENVIRONMENT-FINDINGS.md`. Checks 3, 4b and 5 wait for approval to grant `SYS_ADMIN`.

1. `CapEff` of the standard container decodes to the default set in §4.
2. After the Dockerfile's `unminimize` step, `man ls` renders a real page.
3. The `systemd` lab boots to `systemctl is-system-running` = `running` or `degraded`, with `SYS_ADMIN` only. (Is AppArmor present in Docker Desktop's VM?)
4. `unshare --user --map-root-user true` fails without `SYS_ADMIN` and works with it. `unshare --pid --fork --mount-proc` works in the `sys-admin` lab.
5. Inside the `sys-admin` lab, `/sys/fs/cgroup` is writable or can be remounted, which decides whether `cgroup-create` stays `PARTIAL`.
6. `ping` to the peer works with the default `NET_RAW`.
7. `dmesg` fails without `SYSLOG` (expected EPERM), and `perf_event_paranoid` has its documented value. These are the exact errors the Expert lessons will show.
8. `apt install` of each pre-cached package works with networking disabled (`--network none` scratch container).
9. Bracketed paste is active in `bash -l` with `TERM=xterm-256color`, and "Run in terminal" never executes a command.
10. `man -k snapshot` finds `ps`, which needs the mandb index. The Dockerfile now runs `mandb -q` explicitly after installing man-db.
11. The SwiftData `@Model` classes compile under `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`. If they don't, mark the model classes `nonisolated`; don't change the project setting.
12. Xcode generates `Package.resolved` on first open. The pin lives in the project file (`exactVersion 1.99.6`, commit `2ac12e98beadedc67cd56e622285a38f369075b8`).

## 17. Open questions (please answer when you approve)

- **Q1. Base image.** Ubuntu 24.04 LTS (my recommendation, for GNU coreutils and classic sudo) or 26.04 LTS (newest, with Rust coreutils and sudo-rs)?
- **Q2. systemd lab.** Research shows that systemd as PID 1 under cgroup v2 needs `--cap-add SYS_ADMIN` (§8). Do you approve the `systemd` lab with `SYS_ADMIN` behind the learner consent sheet, used by 7 lessons? If Docker Desktop needs anything beyond §8 (for example `apparmor=unconfined` or a writable host cgroup mount), I'll stop and ask again. If you decline, the fallback teaches systemd from unit files with `systemd-analyze verify` and `systemd-analyze calendar` only, marks the module `PARTIAL`, and grades the journal lesson on files only.
- **Q3. Capability labs.** Do you approve `CAP:NET_ADMIN` (1 lesson) and `CAP:SYS_ADMIN` (3 lessons, in addition to the systemd lab in Q2), each behind the learner consent sheet and limited to a dedicated lab container?
- **Q4. Booting in QEMU (optional).** Lesson 4.3.4 could actually boot a tiny kernel and initramfs under `qemu-system` (TCG, no KVM) inside the container. That would add roughly 150–250 MB to the image. The default is no: build and inspect only.
- **Q5. Bundle identifier and display name.** Is `com.linuxcourse.LinuxCourse`, with the display name "Linux Course", acceptable?
- **Q6. Project generation.** Without Xcode on this machine, I'd hand-write a minimal `project.pbxproj` that uses folder-synchronised groups. The alternative is that you install Xcode first and I create the project from it. Using XcodeGen or Tuist would be a new dependency, so I'm not proposing it.
