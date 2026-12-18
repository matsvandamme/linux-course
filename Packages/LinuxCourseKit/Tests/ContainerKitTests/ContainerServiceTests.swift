import Foundation
import Testing
@testable import ContainerKit
@testable import CourseKit

struct ContainerServiceTests {
    static let docker = URL(filePath: "/opt/homebrew/bin/docker")
    static let configuration = CourseContainerConfiguration(imageVersion: "abc123def456", buildContext: URL(filePath: "/App/Docker"))

    static func makeService(_ runner: MockProcessRunner, dockerPresent: Bool = true) -> ContainerService {
        let locator = DockerLocator(homeDirectory: URL(filePath: "/Users/test")) { url in dockerPresent && url == docker }
        return ContainerService(runner: runner, locator: locator, configuration: configuration,
                                parentEnvironment: ["HOME": "/Users/test", "PATH": "/usr/bin"],
                                readinessAttempts: 3, readinessInterval: .milliseconds(1))
    }

    static func fake(_ world: FakeDocker.World = .init()) -> (FakeDocker, MockProcessRunner) {
        let fake = FakeDocker(world)
        return (fake, MockProcessRunner { fake.handle($0) })
    }

    static func lesson(lab: LabKind = .standard, withReset: Bool = false) throws -> Lesson {
        let directory = FileManager.default.temporaryDirectory.appending(path: "lesson-\(UUID().uuidString)", directoryHint: .isDirectory)
        let exercises = directory.appending(path: "exercises/make-dir")
        try FileManager.default.createDirectory(at: exercises, withIntermediateDirectories: true)
        try "set -euo pipefail\nmkdir -p /home/learner/lessons/navigation\n".write(to: exercises.appending(path: "setup.sh"), atomically: true, encoding: .utf8)
        try "set -uo pipefail\ntest -d /home/learner/notes || { echo 'No ~/notes yet.'; exit 1; }\n".write(to: exercises.appending(path: "check.sh"), atomically: true, encoding: .utf8)
        if withReset {
            try "set -euo pipefail\nuserdel -r guest || true\n".write(to: directory.appending(path: "reset.sh"), atomically: true, encoding: .utf8)
        }
        let manifest = LessonManifest(
            schemaVersion: 1, id: "shell-basics.navigation", title: "Finding your way around", level: .beginner,
            module: "shell-basics", prerequisites: [], estimatedMinutes: 10,
            environment: EnvironmentRequirement(lab: lab, capabilities: Array(lab.permittedCapabilities)),
            sources: [LessonSource(title: "bash(1)")],
            exercises: [Exercise(id: "make-dir", title: "Make a directory", prompt: "Make ~/notes", hints: ["mkdir"],
                                 setup: "exercises/make-dir/setup.sh", solution: "exercises/make-dir/solution.sh",
                                 check: "exercises/make-dir/check.sh", timeoutSeconds: 5)]
        )
        return Lesson(manifest: manifest, directory: directory, markdown: "# Finding your way around")
    }

    // MARK: Locator and engine

    @Test func locatorChecksKnownPathsInOrderAndIgnoresPATH() {
        let home = URL(filePath: "/Users/test")
        let paths = DockerLocator.candidatePaths(homeDirectory: home).map(\.path)
        #expect(paths == [
            "/usr/local/bin/docker", "/opt/homebrew/bin/docker",
            "/Applications/Docker.app/Contents/Resources/bin/docker",
            "/Users/test/.docker/bin/docker", "/Users/test/.orbstack/bin/docker",
        ])
        let found = DockerLocator(homeDirectory: home) { $0.path.hasSuffix("Resources/bin/docker") || $0.path.hasPrefix("/Users") }.locate()
        #expect(found?.path == "/Applications/Docker.app/Contents/Resources/bin/docker")
        #expect(DockerLocator(homeDirectory: home) { _ in false }.locate() == nil)
    }

    @Test func childEnvironmentPutsDockersDirectoryFirst() {
        let env = DockerLocator.environment(for: URL(filePath: "/Applications/Docker.app/Contents/Resources/bin/docker"),
                                            inheriting: ["HOME": "/Users/t", "DOCKER_HOST": "unix:///x.sock", "SECRET": "nope"])
        #expect(env["PATH"]?.hasPrefix("/Applications/Docker.app/Contents/Resources/bin:/usr/local/bin:") == true)
        #expect(env["HOME"] == "/Users/t")
        #expect(env["DOCKER_HOST"] == "unix:///x.sock")
        #expect(env["SECRET"] == nil)
    }

    @Test func engineNotInstalled() async {
        let service = Self.makeService(MockProcessRunner(), dockerPresent: false)
        #expect(await service.engineStatus() == .notInstalled)
    }

    @Test func engineReady() async {
        let (_, runner) = Self.fake()
        let status = await Self.makeService(runner).engineStatus()
        #expect(status == .ready(version: "29.1.0", docker: Self.docker))
        #expect(runner.argumentLists == [["version", "--format", "{{json .}}"]])
    }

    @Test(arguments: [
        ("failed to connect to the docker API at unix:///var/run/docker.sock; check if the path is correct and if the daemon is running: dial unix /var/run/docker.sock: connect: no such file or directory", EngineProblem.notRunning),
        ("Cannot connect to the Docker daemon at unix:///var/run/docker.sock. Is the docker daemon running?", .notRunning),
        ("permission denied while trying to connect to the Docker daemon socket", .permissionDenied),
        ("something odd", .other("something odd")),
    ])
    func engineDownIsClassified(stderr: String, expected: EngineProblem) async {
        let runner = MockProcessRunner { _ in ProcessOutput(exitCode: 1, stdout: #"{"Client":{"Version":"29.1.0"},"Server":null}"#, stderr: stderr) }
        #expect(await Self.makeService(runner).engineStatus() == .daemonUnavailable(expected))
    }

    @Test func imageStatus() async throws {
        let (fake, runner) = Self.fake()
        let service = Self.makeService(runner)
        #expect(try await service.imageStatus() == .missing)
        fake.world.withLock { $0.images = ["linuxcourse/course:000000000000"] }
        #expect(try await service.imageStatus() == .outdated(installed: ["linuxcourse/course:000000000000"]))
        fake.world.withLock { $0.images.append("linuxcourse/course:abc123def456") }
        #expect(try await service.imageStatus() == .ready)
        #expect(runner.argumentLists.allSatisfy { $0.contains("label=com.linuxcourse.managed=true") })
    }

    @Test func buildIsLabelledAndReportsProgress() async throws {
        let log = "#1 [internal] load build definition\n#5 [1/3] FROM docker.io/library/ubuntu:24.04\n#6 [2/3] RUN apt-get install -y man-db\n#7 [3/3] RUN useradd learner"
        let runner = MockProcessRunner { _ in ProcessOutput(exitCode: 0, stdout: log) }
        var fractions: [Double] = []
        for try await progress in Self.makeService(runner).buildImage() { fractions.append(progress.fraction) }
        #expect(fractions.last == 1)
        #expect(fractions == fractions.sorted())
        let args = try #require(runner.argumentLists.first)
        #expect(args.starts(with: ["build", "--progress=plain"]))
        #expect(args.contains("com.linuxcourse.managed=true"))
        #expect(args.contains("linuxcourse/course:abc123def456"))
    }

    @Test func failedBuildThrows() async {
        let runner = MockProcessRunner { _ in ProcessOutput(exitCode: 1, stdout: "#6 [2/3] RUN apt-get update\nE: network down") }
        await #expect(throws: ContainerServiceError.self) {
            for try await _ in Self.makeService(runner).buildImage() {}
        }
    }

    // MARK: Starting

    @Test func startCreatesLabelledVolumeAndContainerWithoutPrivileges() async throws {
        let (fake, runner) = Self.fake()
        let snapshot = try await Self.makeService(runner).startEnvironment()
        #expect(snapshot.name == "linuxcourse-learner")
        let run = try #require(runner.argumentLists.first { $0.first == "run" })
        #expect(run.contains("com.linuxcourse.managed=true"))
        #expect(run.contains("com.linuxcourse.role=learner"))
        #expect(run.contains("type=volume,src=linuxcourse-home,dst=/home/learner"))
        #expect(!run.contains("--privileged"))
        #expect(!run.contains { $0.hasPrefix("--cap-add") })
        #expect(!run.contains { $0.contains("docker.sock") })
        #expect(!run.contains("--pid") && !run.contains("--network"))
        #expect(fake.world.withLock { $0.volumes["linuxcourse-home"] } == true)
        let create = try #require(runner.argumentLists.first { $0.starts(with: ["volume", "create"]) })
        #expect(create.contains("com.linuxcourse.managed=true"))
    }

    @Test func startIsIdempotent() async throws {
        let (fake, runner) = Self.fake()
        let service = Self.makeService(runner)
        try await service.startEnvironment()
        try await service.startEnvironment()
        #expect(fake.world.withLock { $0.containers.count } == 1)
        #expect(await service.state() == .ready)
    }

    @Test func stoppedContainerIsStartedNotRecreated() async throws {
        var world = FakeDocker.World()
        world.volumes["linuxcourse-home"] = true
        world.containers = [.init(id: "c9", name: "linuxcourse-learner", running: false, version: "abc123def456", labelled: true)]
        let (_, runner) = Self.fake(world)
        try await Self.makeService(runner).startEnvironment()
        #expect(runner.argumentLists.contains(["container", "start", "c9"]))
        #expect(!runner.argumentLists.contains { $0.first == "run" })
    }

    @Test func containerFromOlderImageIsRecreatedKeepingTheVolume() async throws {
        var world = FakeDocker.World()
        world.volumes["linuxcourse-home"] = true
        world.containers = [.init(id: "c9", name: "linuxcourse-learner", running: true, version: "old", labelled: true)]
        let (fake, runner) = Self.fake(world)
        try await Self.makeService(runner).startEnvironment()
        #expect(runner.argumentLists.contains(["container", "rm", "--force", "--volumes=false", "c9"]))
        #expect(fake.world.withLock { $0.containers.map(\.version) } == ["abc123def456"])
        #expect(!runner.argumentLists.contains { $0.starts(with: ["volume", "rm"]) })
    }

    @Test func unlabelledNameConflictIsNeverTouched() async {
        var world = FakeDocker.World()
        world.volumes["linuxcourse-home"] = true
        world.containers = [.init(id: "theirs", name: "linuxcourse-learner", running: true, version: "x", labelled: false)]
        let (fake, runner) = Self.fake(world)
        await #expect(throws: ContainerServiceError.nameConflict(kind: "container", name: "linuxcourse-learner")) {
            try await Self.makeService(runner).startEnvironment()
        }
        #expect(fake.world.withLock { $0.containers.map(\.id) } == ["theirs"])
        #expect(!runner.argumentLists.contains { ["rm", "stop", "start"].contains($0.dropFirst().first ?? "") })
    }

    @Test func unlabelledVolumeConflict() async {
        var world = FakeDocker.World()
        world.volumes["linuxcourse-home"] = false
        let (_, runner) = Self.fake(world)
        await #expect(throws: ContainerServiceError.nameConflict(kind: "volume", name: "linuxcourse-home")) {
            try await Self.makeService(runner).startEnvironment()
        }
    }

    @Test func publishesStateChanges() async throws {
        let (_, runner) = Self.fake()
        let service = Self.makeService(runner)
        var iterator = service.stateUpdates.makeAsyncIterator()
        try await service.startEnvironment()
        let first = await iterator.next()
        #expect(first == .starting || first == .ready)
        if first == .starting { #expect(await iterator.next() == .ready) }
    }

    // MARK: Labs

    @Test func labsAddOnlyTheirDeclaredCapability() {
        let commands = DockerCommands(configuration: Self.configuration)
        let placement = ContainerPlacement(volume: "linuxcourse-home", network: "linuxcourse-net")
        #expect(!commands.run(lab: .net, name: "n", role: .lab, placement: placement).contains("--cap-add"))
        let netAdmin = commands.run(lab: .netAdmin, name: "n", role: .lab, placement: placement)
        #expect(netAdmin.contains("NET_ADMIN") && !netAdmin.contains("SYS_ADMIN"))
        #expect(netAdmin.contains("linuxcourse-net"))
        let netLab = commands.run(lab: .netLab, name: "n", role: .lab, placement: placement)
        #expect(netLab.contains("NET_ADMIN") && netLab.contains("SYS_ADMIN"))
        let limits = commands.run(lab: .limits, name: "n", role: .lab, placement: placement)
        #expect(limits.contains("64") && limits.contains("256m"))
        #expect(!limits.contains("--network"))
        let systemd = commands.run(lab: .systemd, name: "n", role: .lab, placement: placement)
        #expect(systemd.contains("/usr/local/lib/linuxcourse/systemd-entrypoint.sh"))
        #expect(systemd.contains("--cgroupns=private") && systemd.contains("SYS_ADMIN"))
        for lab in LabKind.allCases {
            let args = commands.run(lab: lab, name: "n", role: .lab, placement: placement)
            #expect(!args.contains("--privileged"))
            #expect(!args.contains { $0.contains("seccomp=unconfined") || $0.contains("apparmor=unconfined") })
            #expect(args.contains("com.linuxcourse.managed=true"))
        }
        let peer = commands.runPeer(name: "p", network: "linuxcourse-net", role: .peer)
        #expect(peer.contains("com.linuxcourse.managed=true") && peer.contains("peer") && !peer.contains("--cap-add"))
    }

    // MARK: Checks

    @Test func checkPipesTheScriptAsRootAndMapsPass() async throws {
        let (fake, runner) = Self.fake()
        fake.world.withLock { $0.execStdout = "Nice, ~/notes exists.\n" }
        let lesson = try Self.lesson()
        let result = await Self.makeService(runner).runCheck(lesson.exercises[0], lesson: lesson)
        #expect(result.outcome == .passed)
        #expect(result.message == "Nice, ~/notes exists.")
        let request = try #require(runner.requests.last)
        #expect(request.arguments.starts(with: ["exec", "--interactive", "--user", "root", "--workdir", "/"]))
        #expect(request.arguments.suffix(3) == ["linuxcourse-learner", "bash", "-s"])
        #expect(request.arguments.contains("EXERCISE_ID=make-dir"))
        #expect(String(decoding: request.standardInput ?? Data(), as: UTF8.self).contains("test -d /home/learner/notes"))
        #expect(request.timeout == .seconds(5))
    }

    @Test func checkFailureShowsTheScriptMessage() async throws {
        let (fake, runner) = Self.fake()
        fake.world.withLock { $0.execExitCode = 1; $0.execStdout = "No ~/notes yet.\n" }
        let lesson = try Self.lesson()
        let result = await Self.makeService(runner).runCheck(lesson.exercises[0], lesson: lesson)
        #expect(result.outcome == .failed)
        #expect(result.message == "No ~/notes yet.")
    }

    @Test(arguments: [
        (ProcessOutput(exitCode: 0, stdout: ""), CheckResult.Outcome.passed),
        (ProcessOutput(exitCode: 1, stdout: ""), .failed),
        (ProcessOutput(exitCode: 3, stdout: "Almost"), .failed),
        (ProcessOutput(exitCode: 125, stdout: ""), .errored),
        (ProcessOutput(exitCode: 126, stdout: ""), .errored),
        (ProcessOutput(exitCode: 1, stdout: "", stderr: "Error response from daemon: container abc is not running"), .errored),
    ])
    func checkOutcomeMapping(output: ProcessOutput, expected: CheckResult.Outcome) {
        #expect(ContainerService.checkResult(from: output, duration: .zero).outcome == expected)
    }

    @Test func longCheckMessagesAreTruncated() {
        let result = ContainerService.checkResult(from: ProcessOutput(exitCode: 1, stdout: String(repeating: "x", count: 2000)), duration: .zero)
        #expect(result.message.count == CheckResult.maximumMessageLength)
    }

    @Test func checkTimeoutIsAnErrorNotAFail() async throws {
        struct TimingOutRunner: ProcessRunning {
            func run(_ request: ProcessRequest) async throws -> ProcessOutput { throw ProcessError.timedOut }
            func stream(_ request: ProcessRequest) -> AsyncThrowingStream<ProcessEvent, any Error> { .init { $0.finish() } }
        }
        let locator = DockerLocator(homeDirectory: URL(filePath: "/x")) { $0 == Self.docker }
        let service = ContainerService(runner: TimingOutRunner(), locator: locator, configuration: Self.configuration)
        let lesson = try Self.lesson()
        let result = await service.runCheck(lesson.exercises[0], lesson: lesson)
        #expect(result.outcome == .errored)
        #expect(result.message.contains("5 seconds"))
    }

    // MARK: Resets

    @Test func resetLessonRunsResetThenWipesWorkspaceThenSetup() async throws {
        let (_, runner) = Self.fake()
        let lesson = try Self.lesson(withReset: true)
        try await Self.makeService(runner).resetLesson(lesson)
        let scripts = runner.requests.compactMap { $0.standardInput.map { String(decoding: $0, as: UTF8.self) } }
        #expect(scripts.count == 3)
        #expect(scripts[0].contains("userdel -r guest"))
        #expect(scripts[1].contains("rm -rf -- '/home/learner/lessons/navigation'"))
        #expect(scripts[2].contains("mkdir -p /home/learner/lessons/navigation"))
    }

    @Test func failingSetupIsReported() async throws {
        let (fake, runner) = Self.fake()
        fake.world.withLock { $0.execExitCode = 1; $0.execStderr = "mkdir: cannot create" }
        let lesson = try Self.lesson()
        await #expect(throws: ContainerServiceError.self) {
            try await Self.makeService(runner).runSetup(lesson.exercises[0], lesson: lesson)
        }
    }

    @Test func resetEverythingRemovesOnlyLabelledResources() async throws {
        var world = FakeDocker.World()
        world.volumes = ["linuxcourse-home": true, "their-volume": false]
        world.networks = ["linuxcourse-net": true]
        world.containers = [
            .init(id: "c1", name: "linuxcourse-learner", running: true, version: "abc123def456", labelled: true),
            .init(id: "c2", name: "linuxcourse-lab-net", running: true, version: "abc123def456", labelled: true),
            .init(id: "theirs", name: "postgres", running: true, version: "x", labelled: false),
        ]
        let (fake, runner) = Self.fake(world)
        try await Self.makeService(runner).resetEverything()
        #expect(runner.argumentLists.contains(["container", "rm", "--force", "--volumes=false", "c1", "c2"]))
        #expect(runner.argumentLists.contains(["volume", "rm", "linuxcourse-home"]))
        #expect(runner.argumentLists.contains(["network", "rm", "linuxcourse-net"]))
        let after = fake.world.withLock { $0 }
        #expect(after.containers.contains { $0.id == "theirs" })
        #expect(after.volumes["their-volume"] == false)
        #expect(after.containers.contains { $0.name == "linuxcourse-learner" && $0.running })
        for args in runner.argumentLists where ["rm", "stop"].contains(args.dropFirst().first ?? "") {
            #expect(!args.contains("theirs") && !args.contains("their-volume"))
        }
    }

    // MARK: Terminal

    @Test func terminalLaunchesAnInteractiveLoginShellAsLearner() async throws {
        let service = Self.makeService(MockProcessRunner())
        let launch = try await service.terminalLaunch(container: "linuxcourse-learner")
        #expect(launch.executable == Self.docker)
        #expect(launch.arguments == [
            "exec", "--interactive", "--tty", "--user", "learner", "--workdir", "/home/learner",
            "--env", "USER=learner", "--env", "LOGNAME=learner", "--env", "TERM=xterm-256color", "--env", "COLORTERM=truecolor", "--env", "LINUXCOURSE_TERMINAL=1",
            "linuxcourse-learner", "bash", "-l",
        ])
        #expect(launch.environment["PATH"]?.hasPrefix("/opt/homebrew/bin") == true)
    }

    @Test func detachedTerminalShellsAreEndedAsTheLearner() async throws {
        let runner = MockProcessRunner()
        await Self.makeService(runner).endDetachedTerminalShells(in: "linuxcourse-learner")
        let request = try #require(runner.requests.last)
        #expect(request.arguments == ["exec", "--interactive", "--user", "learner", "--workdir", "/",
                                      "linuxcourse-learner", "bash", "-s"])
        let script = String(decoding: try #require(request.standardInput), as: UTF8.self)
        #expect(script.contains("pgrep -P 0 -x bash"))
        #expect(script.contains("grep -qx 'LINUXCOURSE_TERMINAL=1'"))
        #expect(script.contains("kill -HUP"))
    }

    @Test func networkLabsGetANetworkAndAPeer() async throws {
        let (fake, runner) = Self.fake()
        try await Self.makeService(runner).prepareLab(.net)
        let world = fake.world.withLock { $0 }
        #expect(world.networks["linuxcourse-net"] == true)
        #expect(world.containers.map(\.name).sorted() == ["linuxcourse-lab-net", "linuxcourse-peer"])
        let run = try #require(runner.argumentLists.first { $0.first == "run" && $0.contains("linuxcourse-lab-net") })
        #expect(run.contains("linuxcourse-net"))
    }

    @Test func scratchResourcesCarryTheRunLabelAndCleanupIsScoped() async throws {
        var world = FakeDocker.World()
        world.containers = [.init(id: "other", name: "linuxcourse-verify-otherrun", running: true, version: "abc123def456", labelled: true)]
        let (_, runner) = Self.fake(world)
        let service = Self.makeService(runner)
        let name = try await service.createScratchContainer(lab: .net, suffix: "r1-x", runID: "r1")
        #expect(name == "linuxcourse-verify-r1-x")
        let creating = runner.argumentLists.filter { ["run", "volume", "network"].contains($0.first ?? "") && $0.contains("create") || $0.first == "run" }
        #expect(!creating.isEmpty)
        for args in creating { #expect(args.contains("com.linuxcourse.verify-run=r1"), "\(args)") }
        try await service.removeScratchContainers(runID: "r1")
        let listing = try #require(runner.argumentLists.last { $0.starts(with: ["container", "ls"]) })
        #expect(listing.contains("label=com.linuxcourse.verify-run=r1"))
    }

    @Test func labLessonsTargetTheLabContainer() throws {
        let service = Self.makeService(MockProcessRunner())
        #expect(service.containerName(for: try Self.lesson()) == "linuxcourse-learner")
        #expect(service.containerName(for: try Self.lesson(lab: .net)) == "linuxcourse-lab-net")
    }
}

struct BuildProgressParserTests {
    @Test func parsesStepsAndNeverGoesBackwards() {
        var parser = BuildProgressParser()
        #expect(parser.consume("#1 [internal] load .dockerignore").step == 0)
        let a = parser.consume("#5 [2/12] RUN apt-get install -y unminimize && yes | unminimize")
        #expect(a.step == 2 && a.totalSteps == 12)
        #expect(a.message == "Restoring manual pages")
        let b = parser.consume("#5 0.532 Reading package lists...")
        #expect(b.step == 2 && b.logLine == "#5 0.532 Reading package lists...")
        let c = parser.consume("#4 [1/12] FROM docker.io/library/ubuntu:24.04@sha256:abc")
        #expect(c.step == 2)
        let d = parser.consume("#9 [oci 2/3] RUN tar -C /opt -xf layout.tar")
        #expect(d.step == 2 && d.totalSteps == 12)
        #expect(parser.consume("#12 [12/12] COPY motd /etc/motd").fraction == 1)
    }
}
