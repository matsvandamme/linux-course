# Phase 2 status (2026-12-18, after installing Xcode 27.3 and Docker Desktop)

## Acceptance criteria

| Criterion | Evidence | Status |
|---|---|---|
| `xcodebuild -scheme LinuxCourse build` with zero warnings | clean build: `** BUILD SUCCEEDED **`, 0 compiler errors or warnings (including dependencies). The only other "warning" line in the log is the App Intents metadata tool's notice that the app has no App Intents | ✔, needs `-skipPackagePluginValidation` (see below) |
| `xcodebuild test` passes | `** TEST SUCCEEDED **`: CourseKit 75, ContainerKit 43, ProgressKit 10, DesignSystem 7 (Swift Testing; parameterised tests count once). 10 consecutive runs passed after the process-runner lifetime fix | ✔ |
| Tests cover the manifest parser, content validator, ContainerService with a mocked runner, and the highlighter | `ManifestParserTests`, `ContentValidatorTests` + `ShippedContentTests`, `ContainerServiceTests` (`MockProcessRunner`/`FakeDocker`), `ShellHighlighterTests` | ✔ |
| `scripts/verify-content.sh`: 0 failures; every fresh check fails | 11/11 exercises: fresh→fail, solved→pass, reset→fail. 9/9 console blocks run, with `verify=output` transcripts matching exactly | ✔ |
| Docker stopped → setup screen, no crash | `docs/screenshots/setup-docker-stopped-light.png`; the process was still running afterwards | ✔ |
| Reset lesson returns the starting state | `verify-content` step 5 runs the app's own `resetLesson` on every lesson, and every check fails again afterwards | ✔ |
| Progress persists across relaunches | Exercise 1, passed in the light-mode session, showed "You solved this earlier." after quit and relaunch (`exercise-failed-dark.png`, `exercise-passed-dark.png`); the dashboard shows 18% and a 1-day streak | ✔ |
| Screenshots, light and dark | `docs/screenshots/{onboarding,dashboard,lesson-terminal,exercise-passed,exercise-failed}-{light,dark}.png` (10 files) | ✔ |
| Increase Contrast and Reduce Transparency | Both settings turned on in System Settings (and restored to off afterwards): `docs/screenshots/a11y-dashboard-{light,dark}.png` and `a11y-lesson-{light,dark}.png` show solid surfaces, stronger separators and readable text in both appearances. The colour sets' high-contrast variants are also checked numerically by `DesignSystemTests` | ✔ |

## Build note

SwiftTerm 1.99.6 contains a build-tool plugin (`SwiftTermBuildInfoPlugin`, which generates git and terminfo info; I read its source). Xcode won't run an untrusted plugin, so the command-line build is `xcodebuild -scheme LinuxCourse -skipPackagePluginValidation build`. In the Xcode app, click **Trust & Enable** once. Every recent SwiftTerm release has this plugin; the last one without it (1.13.0) lacks APIs the app uses.

SwiftTerm also resolves swift-argument-parser, swift-png and `h`, but none of them is built into the app: swift-png applies only to Linux, Windows, WASI and Android, and swift-argument-parser is used only by SwiftTerm's own `Termcast` tool.

## Bugs that only real runs found (all fixed)

1. **Checks couldn't see the terminal.** Root lacks `CAP_SYS_PTRACE`, so it can't read the learner's `/proc/<pid>/environ` or `cwd`. `checklib.sh` now inspects them as the learner. See ENVIRONMENT-FINDINGS.md.
2. **Crash on first terminal connect.** A lazy `view` property's initialiser re-entered itself, overflowing the stack. Fixed in `TerminalController`.
3. **Rare hang in `FoundationProcessRunner`.** The `Process` could be deallocated before the child exited, so `terminationHandler` never fired. It's now kept alive until exit.
4. **Missing imports.** `MemberImportVisibility` flagged them; every file now imports what it uses.
5. **The scheme found no test bundles.** Fixed with a test plan plus a folder reference to the local package.

## UX fixes made from reviewing the screenshots

- ⌘↩ and ⇧⌘H scroll the affected exercise card into view.
- The hint button appears only in the failure callout while a failure is showing, and disappears after a pass.
- The setup steps no longer pin buttons to the window's bottom edge.
- The duplicated "Up next" header is gone.
- macOS no longer silently terminates the app in the background (automatic and sudden termination are disabled), since it owns a live terminal session.

## Remaining deviations from DESIGN.md

- The split view doesn't remember its divider position (`HSplitView` doesn't expose it).
- The 10% accent wash on a passed card's header isn't implemented; the stroke, symbol and label carry the passed state.
- The sidebar uses the system's standard macOS 26 sidebar treatment; there's no custom glass on top of it.
