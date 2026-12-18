<!-- prettier-ignore -->
<div align="center">

<img src="./docs/app-icon-1024.png" alt="" align="center" height="96" />

# Linux Course

[![Latest release](https://img.shields.io/github/v/release/matsvandamme/linux-course?style=flat-square)](https://github.com/matsvandamme/linux-course/releases/latest)
![macOS 26](https://img.shields.io/badge/macOS-26-000000?style=flat-square&logo=apple&logoColor=white)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white)
![Docker Desktop](https://img.shields.io/badge/Docker_Desktop-required-2496ED?style=flat-square&logo=docker&logoColor=white)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow?style=flat-square)](LICENSE)

Learn Linux from your first command to namespaces and containers, in a native Mac app with a real Linux terminal next to every lesson.

[Overview](#overview) • [Curriculum](#curriculum) • [Get started](#get-started) • [Build from source](#build-from-source) • [How it works](#how-it-works) • [Limitations](#limitations)

![Linux Course: a lesson on the left, a live Ubuntu terminal on the right](./docs/screenshots/readme-lesson-light.png)

</div>

## Overview

Linux Course is a macOS app that teaches Linux by doing. Each lesson is a short read with commands you can run in the Ubuntu 24.04 terminal beside it. Exercises are graded by checking the actual state of that Linux system, not by matching what you typed: if the task is to make a file executable, the check looks at the file.

- **148 lessons and 379 exercises** across four levels, from the shell to kernel internals.
- **A real Linux system**: an app-managed Docker container running Ubuntu 24.04, with `man` pages, compilers, network services and a second "peer" machine for networking lessons.
- **Checks that judge results**: every exercise fails on a fresh system, passes after a correct solution and fails again after **Reset Lesson**. That's verified automatically for the whole course.
- **Labs for advanced topics**: systemd, firewalls, namespaces and cgroups run in separate containers that get exactly the extra Linux capabilities they need, and only after you agree.
- **Progress that stays on your Mac**: lessons, exercises and streaks are stored locally with SwiftData. No accounts, no analytics, no network services.
- **A native Mac app**: SwiftUI with Liquid Glass, light and dark mode, Increase Contrast and Reduce Transparency, keyboard shortcuts for every action.

> [!NOTE]
> The lessons were researched against primary sources (man pages, kernel.org documentation, RFCs and project manuals) and every command shown with output was run in the course container. Where a container can't show something, a lesson says so instead of inventing output.

## Curriculum

| Level | Modules | Lessons | Exercises |
|---|---|---|---|
| **Beginner** | Shell basics · Getting to know your system · The filesystem · Files and text · Permissions | 25 | 66 |
| **Intermediate** | Processes · Pipes and redirection · Regular expressions and text processing · Archives, compression and backups · Package management · Users and groups · Shell environment · Shell scripting | 42 | 111 |
| **Advanced** | systemd and services · Logs · Linux and hardware · Storage · Networking fundamentals · Network tools and troubleshooting · Network services · Security hardening | 44 | 112 |
| **Expert** | Processes and memory internals · Namespaces and cgroups · Performance and tracing · Building and debugging software · Kernel and boot basics · Advanced networking · Security internals · Containers from first principles | 37 | 90 |

The full outline, with each lesson's objectives and lab, is in [docs/CURRICULUM.md](docs/CURRICULUM.md).

<div align="center">
  <img src="./docs/screenshots/readme-dashboard-light.png" alt="The dashboard with overall progress, levels and the next lessons" width="720" />
</div>

## Get started

### Requirements

- macOS 26 or later. Developed and tested on Apple silicon.
- [Docker Desktop](https://www.docker.com/products/docker-desktop/), running.
- About 2 GB of free disk space for the course image.

### Install the app

1. Download `Linux-Course-<version>.zip` from the [latest release](https://github.com/matsvandamme/linux-course/releases/latest).
2. Unzip it and move **Linux Course** to your Applications folder.
3. Open it.

> [!IMPORTANT]
> The release is ad-hoc signed, not notarized by Apple, so macOS blocks it the first time. After the first attempt to open it, go to **System Settings › Privacy & Security** and click **Open Anyway**. Alternatively, remove the download quarantine in Terminal:
>
> ```bash
> xattr -dr com.apple.quarantine "/Applications/Linux Course.app"
> ```
>
> If you'd rather not run a downloaded build, [build it from source](#build-from-source).

### First launch

The app checks that Docker Desktop is installed and running, then builds the course image from the Dockerfile bundled inside it. This happens once and takes a few minutes, depending on your connection. After that, pick a lesson and start typing in the terminal on the right.

| Shortcut | Action |
|---|---|
| <kbd>⌘</kbd> <kbd>↩</kbd> | Check the current exercise |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>H</kbd> | Show the next hint |
| <kbd>⌘</kbd> <kbd>]</kbd> / <kbd>⌘</kbd> <kbd>[</kbd> | Next / previous lesson |
| <kbd>⌘</kbd> <kbd>L</kbd> | Continue where you left off |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>R</kbd> | Reset the current lesson |

## Build from source

You need Xcode 27.3 or later (the version this project is built and tested with) and Docker Desktop.

```bash
git clone https://github.com/matsvandamme/linux-course.git
cd linux-course
open LinuxCourse.xcodeproj
```

Xcode asks once to **Trust & Enable** the build plugin of [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm), the terminal emulator and the project's only dependency. From the command line, pass `-skipPackagePluginValidation` instead:

```bash
xcodebuild -project LinuxCourse.xcodeproj -scheme LinuxCourse -skipPackagePluginValidation build
xcodebuild -project LinuxCourse.xcodeproj -scheme LinuxCourse -skipPackagePluginValidation test
```

### Verify the course content

`scripts/verify-content.sh` validates every lesson and then runs each exercise in fresh, labelled containers: setup, check (must fail), reference solution, check (must pass), reset, check (must fail again). It also runs every command transcript marked for verification and compares the output.

```bash
scripts/verify-content.sh --validate-only            # structure only, no Docker needed
scripts/verify-content.sh --allow-labs --module storage
scripts/verify-content.sh --strict --allow-labs      # the whole course
```

## How it works

```
App (SwiftUI)                         Packages/LinuxCourseKit
├─ lessons, exercise cards  ───────►  CourseKit     lesson manifests, Markdown, shell highlighting, validation
├─ SwiftTerm terminal                 ContainerKit  Docker CLI wrapper: image, containers, labs, scripts
├─ progress (SwiftData)               ProgressKit   progress summaries and streaks
└─ design tokens            ───────►  DesignSystem  colours, type, spacing, progress rings
                                      verify-content  the content verifier
Content/   lessons: lesson.md + lesson.json + setup/check/solution/reset scripts
Docker/    the course image (Ubuntu 24.04) and its helper scripts
```

The app talks to Docker only through the `docker` command-line tool, found at its known install locations, and never runs as root on your Mac.

> [!TIP]
> Every Docker image, container, volume and network the app creates carries the label `com.linuxcourse.managed=true`, and the app only ever touches resources with that label. Containers never run with `--privileged`; labs add individual capabilities such as `SYS_ADMIN` or `NET_ADMIN`, and the app shows which ones before starting a lab.

More detail is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) (architecture), [docs/DESIGN.md](docs/DESIGN.md) (design system) and [docs/AUTHORING.md](docs/AUTHORING.md) (how lessons are written and verified).

## Limitations

The course runs in containers on Docker Desktop's Linux virtual machine, not on a Linux system of its own. A few things therefore look different from a real Ubuntu machine, and the lessons point them out where they matter:

- `uname -r` shows Docker Desktop's kernel (for example `7.0.14-linuxkit`), not an Ubuntu kernel, and every container shares it.
- The terminal is not a login session, so `who`, `w` and `last` show no logins.
- Some kernel features are hidden or blocked: `dmesg`, `/proc/interrupts`, loading kernel modules, `perf` and eBPF, and real disk devices.
- The hardware lessons describe the virtual hardware of Docker Desktop's VM. They have only been tested on Apple silicon.
