import CourseKit
import Foundation
import os

/// Owns every interaction with Docker. An actor because it holds shared mutable state
/// (cached state, the in-flight start). All process work happens in the runner, off the main actor.
public actor ContainerService {
    let runner: any ProcessRunning
    let locator: DockerLocator
    public nonisolated let configuration: CourseContainerConfiguration
    let commands: DockerCommands
    let parentEnvironment: [String: String]
    let readinessAttempts: Int
    let readinessInterval: Duration

    private var startTask: Task<ContainerSnapshot, any Error>?
    private var lastState: ContainerState = .stopped
    private let stateContinuation: AsyncStream<ContainerState>.Continuation
    public nonisolated let stateUpdates: AsyncStream<ContainerState>

    public init(
        runner: any ProcessRunning,
        locator: DockerLocator = DockerLocator(),
        configuration: CourseContainerConfiguration,
        parentEnvironment: [String: String] = ProcessInfo.processInfo.environment,
        readinessAttempts: Int = 40,
        readinessInterval: Duration = .milliseconds(250)
    ) {
        self.runner = runner
        self.locator = locator
        self.configuration = configuration
        self.commands = DockerCommands(configuration: configuration)
        self.parentEnvironment = parentEnvironment
        self.readinessAttempts = readinessAttempts
        self.readinessInterval = readinessInterval
        (stateUpdates, stateContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    // MARK: - Engine and image

    public func engineStatus() async -> EngineStatus {
        guard let docker = locator.locate() else { return .notInstalled }
        do {
            let output = try await runner.run(request(docker, commands.version(), timeout: .seconds(10)))
            if output.succeeded, let version = Self.serverVersion(fromVersionJSON: output.standardOutput) {
                return .ready(version: version, docker: docker)
            }
            return .daemonUnavailable(EngineProblem.classify(stderr: output.stderr))
        } catch ProcessError.timedOut {
            return .daemonUnavailable(.other("Docker did not answer within 10 seconds."))
        } catch {
            return .daemonUnavailable(.other(String(describing: error)))
        }
    }

    static func serverVersion(fromVersionJSON data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let server = object["Server"] as? [String: Any] else { return nil }
        return server["Version"] as? String
    }

    public func imageStatus() async throws -> ImageStatus {
        let output = try await docker(commands.listImages())
        let references = output.stdout.split(separator: "\n").compactMap { line -> String? in
            guard let data = line.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let repository = object["Repository"] as? String, let tag = object["Tag"] as? String else { return nil }
            return "\(repository):\(tag)"
        }
        if references.contains(configuration.imageReference) { return .ready }
        let older = references.filter { $0.hasPrefix(configuration.imageRepository + ":") }
        return older.isEmpty ? .missing : .outdated(installed: older)
    }

    /// Builds the course image, reporting monotonic progress. Finishes by throwing on failure.
    public nonisolated func buildImage() -> AsyncThrowingStream<BuildProgress, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let docker = try await self.dockerURL()
                    let request = await self.request(docker, self.commands.build(), timeout: nil)
                    var parser = BuildProgressParser()
                    var tail: [String] = []
                    for try await event in self.runner.stream(request) {
                        switch event {
                        case .stdout(let line), .stderr(let line):
                            tail = Array((tail + [line]).suffix(20))
                            continuation.yield(parser.consume(line))
                        case .exited(let code):
                            if code != 0 {
                                throw ContainerServiceError.commandFailed(command: "build", exitCode: code, stderr: tail.joined(separator: "\n"))
                            }
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - Learner environment

    public func state() async -> ContainerState {
        do {
            let containers = try await managedContainers()
            let learner = containers.first { $0.name == configuration.learnerContainer }
            let state: ContainerState = learner?.isRunning == true ? .ready : .stopped
            publish(state)
            return state
        } catch {
            let state = ContainerState.unavailable(String(describing: error))
            publish(state)
            return state
        }
    }

    /// Creates (or starts) the learner container and waits until `docker exec` works. Idempotent;
    /// concurrent callers share one in-flight start.
    @discardableResult
    public func startEnvironment() async throws -> ContainerSnapshot {
        Self.log.debug("startEnvironment (in flight: \(self.startTask != nil, privacy: .public))")
        if let startTask { return try await startTask.value }
        let task = Task {
            try await self.performStart(lab: .standard, name: self.configuration.learnerContainer, role: .learner,
                                        placement: self.commands.learnerPlacement)
        }
        startTask = task
        defer { startTask = nil }
        publish(.starting)
        do {
            let snapshot = try await task.value
            publish(.ready)
            return snapshot
        } catch {
            publish(.unavailable(String(describing: error)))
            throw error
        }
    }

    public func stopEnvironment() async throws {
        let containers = try await managedContainers()
        for container in containers where container.isRunning {
            _ = try await docker(commands.stop(container.id))
        }
        publish(.stopped)
    }

    /// Starts the container for a lab profile (only after the learner approved its capabilities).
    /// Networking labs also get the private network and the peer container.
    @discardableResult
    public func prepareLab(_ lab: LabKind) async throws -> ContainerSnapshot {
        guard lab != .standard else { return try await startEnvironment() }
        var placement = commands.learnerPlacement
        if lab.hasPeer {
            try await ensureNetwork(configuration.labNetwork, extraLabels: [])
            try await ensurePeer(name: configuration.peerContainer, network: configuration.labNetwork, role: .peer, extraLabels: [])
            placement.network = configuration.labNetwork
        }
        let snapshot = try await performStart(lab: lab, name: configuration.labContainerName(lab), role: .lab, placement: placement)
        if lab == .systemd { try await waitForSystemd(snapshot.name) }
        return snapshot
    }

    /// Removes a lab container (and, for networking labs, the peer so it restarts clean).
    public func tearDownLab(_ lab: LabKind) async throws {
        guard lab != .standard else { return }
        var names = [configuration.labContainerName(lab)]
        if lab.hasPeer { names.append(configuration.peerContainer) }
        let ids = try await managedContainers().filter { names.contains($0.name) }.map(\.id)
        if !ids.isEmpty { _ = try await docker(commands.remove(ids)) }
    }

    /// The container a lesson's terminal and checks target.
    public nonisolated func containerName(for lesson: Lesson) -> String {
        let lab = lesson.manifest.environment.lab
        return lab == .standard ? configuration.learnerContainer : configuration.labContainerName(lab)
    }

    private func performStart(lab: LabKind, name: String, role: ContainerRole, placement: ContainerPlacement) async throws -> ContainerSnapshot {
        try await ensureVolume()
        let containers = try await managedContainers()
        var snapshot = containers.first { $0.name == name }

        if let existing = snapshot, existing.imageVersion != configuration.imageVersion {
            // Built from an older image: recreate it. The home volume is kept.
            _ = try await docker(commands.remove([existing.id]))
            snapshot = nil
        }
        if snapshot == nil {
            try await refuseUnlabelled(kind: "container", name: name)
            let output = try await docker(commands.run(lab: lab, name: name, role: role, placement: placement))
            let id = output.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            snapshot = ContainerSnapshot(id: id, name: name, isRunning: true, imageVersion: configuration.imageVersion)
        } else if snapshot?.isRunning == false, let id = snapshot?.id {
            _ = try await docker(commands.start(id))
            snapshot?.isRunning = true
        }
        try await waitUntilReady(name)
        return snapshot!
    }

    private func waitUntilReady(_ container: String) async throws {
        let docker = try dockerURL()
        for _ in 0..<readinessAttempts {
            let output = try await runner.run(request(docker, commands.readinessProbe(container: container), timeout: .seconds(5)))
            if output.succeeded { return }
            try await Task.sleep(for: readinessInterval)
        }
        throw ContainerServiceError.containerDidNotBecomeReady
    }

    private func ensureVolume() async throws {
        let volumes = try await docker(commands.listVolumes()).stdout.split(separator: "\n").map(String.init)
        guard !volumes.contains(configuration.homeVolume) else { return }
        try await refuseUnlabelled(kind: "volume", name: configuration.homeVolume)
        _ = try await docker(commands.createVolume(configuration.homeVolume))
    }

    private func ensureNetwork(_ name: String, extraLabels: [String]) async throws {
        let networks = try await docker(commands.listNetworks()).stdout.split(separator: "\n").map(String.init)
        guard !networks.contains(name) else { return }
        try await refuseUnlabelled(kind: "network", name: name)
        _ = try await docker(commands.createNetwork(name, extraLabels: extraLabels))
    }

    /// Starts the peer (SSH, web, DNS) if it isn't running, and waits until it answers.
    private func ensurePeer(name: String, network: String, role: ContainerRole, extraLabels: [String]) async throws {
        let existing = try await managedContainers().first { $0.name == name }
        if let existing, existing.imageVersion != configuration.imageVersion || !existing.isRunning {
            _ = try await docker(commands.remove([existing.id]))
        } else if existing != nil {
            return
        }
        try await refuseUnlabelled(kind: "container", name: name)
        _ = try await docker(commands.runPeer(name: name, network: network, role: role, extraLabels: extraLabels))
        try await waitUntilReady(name)
    }

    /// If a resource with our name exists without our label, stop: it belongs to someone else.
    private func refuseUnlabelled(kind: String, name: String) async throws {
        let docker = try dockerURL()
        let output = try await runner.run(request(docker, commands.inspect(kind: kind, name: name), timeout: .seconds(10)))
        if output.succeeded { throw ContainerServiceError.nameConflict(kind: kind, name: name) }
    }

    /// Containers carrying the managed label. Destructive operations only ever use ids from this list.
    func managedContainers() async throws -> [ContainerSnapshot] {
        let output = try await docker(commands.listContainers())
        return output.stdout.split(separator: "\n").compactMap { line in
            guard let data = line.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let id = object["ID"] as? String, let names = object["Names"] as? String else { return nil }
            let labels = (object["Labels"] as? String) ?? ""
            let version = labels.split(separator: ",")
                .first { $0.hasPrefix("com.linuxcourse.image-version=") }
                .map { String($0.dropFirst("com.linuxcourse.image-version=".count)) }
            return ContainerSnapshot(
                id: id, name: names.split(separator: ",").first.map(String.init) ?? names,
                isRunning: (object["State"] as? String) == "running", imageVersion: version
            )
        }
    }

    // MARK: - Exercises

    public func runSetup(_ exercise: Exercise, lesson: Lesson, in container: String? = nil) async throws {
        guard let setup = exercise.setup else { return }
        let output = try await runScript(lesson.scriptURL(setup), lesson: lesson, exercise: exercise, user: "root",
                                         workingDirectory: "/", timeout: .seconds(60), container: container)
        guard output.succeeded else {
            throw ContainerServiceError.setupFailed(exercise: exercise.id, output: (output.stdout + output.stderr).trimmed(to: 600))
        }
    }

    public func runCheck(_ exercise: Exercise, lesson: Lesson, in container: String? = nil) async -> CheckResult {
        let clock = ContinuousClock()
        let start = clock.now
        do {
            let output = try await runScript(lesson.scriptURL(exercise.check), lesson: lesson, exercise: exercise, user: "root",
                                             workingDirectory: "/", timeout: .seconds(exercise.timeoutSeconds), container: container)
            return Self.checkResult(from: output, duration: clock.now - start)
        } catch ProcessError.timedOut {
            return CheckResult(outcome: .errored, message: "The check took longer than \(exercise.timeoutSeconds) seconds.", duration: clock.now - start)
        } catch {
            return CheckResult(outcome: .errored, message: "Couldn't run the check: \(error)", duration: clock.now - start)
        }
    }

    /// Maps a check's process result to an outcome. `docker exec` reserves 125–127 for its own failures,
    /// and a daemon error with no output means the check never ran.
    static func checkResult(from output: ProcessOutput, duration: Duration) -> CheckResult {
        let message = output.stdout.trimmed(to: CheckResult.maximumMessageLength)
        if output.exitCode == 0 {
            return CheckResult(outcome: .passed, message: message, duration: duration)
        }
        if (125...127).contains(output.exitCode) || (message.isEmpty && output.stderr.contains("Error response from daemon")) {
            return CheckResult(outcome: .errored, message: "The Linux environment isn't running.", duration: duration)
        }
        return CheckResult(outcome: .failed, message: message.isEmpty ? "Not quite yet." : message, duration: duration)
    }

    /// Returns the lesson to its starting state (ARCHITECTURE.md §11.3). Progress is not touched.
    /// `container` targets a specific container (verify-content's scratch containers) and skips lab rebuilding.
    public func resetLesson(_ lesson: Lesson, in targetContainer: String? = nil) async throws {
        let lab = lesson.manifest.environment.lab
        if lab != .standard && targetContainer == nil {
            try await tearDownLab(lab)
            try await prepareLab(lab)
        }
        let container = targetContainer ?? containerName(for: lesson)
        if FileManager.default.fileExists(atPath: lesson.resetScriptURL.path) {
            let output = try await runScript(lesson.resetScriptURL, lesson: lesson, exercise: nil, user: "root",
                                             workingDirectory: "/", timeout: .seconds(60), container: container)
            guard output.succeeded else { throw ContainerServiceError.resetFailed(output: (output.stdout + output.stderr).trimmed(to: 600)) }
        }
        // End the terminal's shell too: checks may read its working directory, and the app
        // reconnects a fresh session after a reset.
        let wipe = """
            set -euo pipefail
            source /usr/local/lib/linuxcourse/checklib.sh
            end_terminal_sessions
            rm -rf -- \(Self.shellQuoted(lesson.workspacePath))

            """
        let output = try await runInline(wipe, container: container, user: "root", lesson: lesson)
        guard output.succeeded else { throw ContainerServiceError.resetFailed(output: output.stderr.trimmed(to: 600)) }
        for exercise in lesson.exercises {
            try await runSetup(exercise, lesson: lesson, in: container)
        }
    }

    /// Brings a container to a lesson's starting state without first ending sessions or wiping:
    /// `reset.sh` (if any), then every setup. Used on fresh containers.
    public func prepareStartingState(_ lesson: Lesson, in container: String, exercises: [Exercise]? = nil) async throws {
        if FileManager.default.fileExists(atPath: lesson.resetScriptURL.path) {
            let output = try await runScript(lesson.resetScriptURL, lesson: lesson, exercise: nil, user: "root",
                                             workingDirectory: "/", timeout: .seconds(60), container: container)
            guard output.succeeded else { throw ContainerServiceError.resetFailed(output: (output.stdout + output.stderr).trimmed(to: 600)) }
        }
        for exercise in exercises ?? lesson.exercises {
            try await runSetup(exercise, lesson: lesson, in: container)
        }
    }

    /// Runs an exercise's reference solution as the learner (verify-content only).
    public func runSolution(_ exercise: Exercise, lesson: Lesson, in container: String) async throws -> ProcessOutput {
        try await runScript(lesson.scriptURL(exercise.solution), lesson: lesson, exercise: exercise,
                            user: configuration.learnerUser, workingDirectory: configuration.learnerHome,
                            timeout: .seconds(60), container: container)
    }

    // MARK: - Scratch containers (verify-content)

    /// Starts a fresh, labelled `verify` container with its own empty home volume (and, for
    /// networking labs, its own network and peer) and waits until it's ready. Everything carries
    /// the run's label, so parallel verification runs never touch each other's resources.
    public func createScratchContainer(lab: LabKind, suffix: String, runID: String) async throws -> String {
        let name = "linuxcourse-verify-\(suffix)"
        let labels = ["com.linuxcourse.role=\(ContainerRole.verify.rawValue)", "\(DockerCommands.verifyRunLabel)=\(runID)"]
        try await refuseUnlabelled(kind: "volume", name: name)
        try await refuseUnlabelled(kind: "container", name: name)
        var placement = ContainerPlacement(volume: name, network: nil, extraLabels: ["\(DockerCommands.verifyRunLabel)=\(runID)"])
        if lab.hasPeer {
            let network = "\(name)-net"
            try await ensureNetwork(network, extraLabels: labels)
            try await ensurePeer(name: "\(name)-peer", network: network, role: .verify, extraLabels: ["\(DockerCommands.verifyRunLabel)=\(runID)"])
            placement.network = network
        }
        try await docker(commands.createVolume(name, extraLabels: labels))
        try await docker(commands.run(lab: lab, name: name, role: .verify, placement: placement))
        try await waitUntilReady(name)
        if lab == .systemd { try await waitForSystemd(name) }
        return name
    }

    /// Removes the containers, volumes and networks of one verification run, found by label only.
    public func removeScratchContainers(runID: String) async throws {
        let filter = ["label=\(DockerCommands.verifyRunLabel)=\(runID)"]
        let containers = try await docker(commands.listContainers(extraFilters: filter)).stdout.split(separator: "\n").compactMap { line -> String? in
            guard let data = line.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
            return object["ID"] as? String
        }
        if !containers.isEmpty { try await docker(commands.remove(containers)) }
        let volumes = try await docker(commands.listVolumes(extraFilters: filter)).stdout.split(separator: "\n").map(String.init)
        if !volumes.isEmpty { try await docker(commands.removeVolumes(volumes)) }
        let networks = try await docker(commands.listNetworks(extraFilters: filter)).stdout.split(separator: "\n").map(String.init)
        if !networks.isEmpty { try await docker(commands.removeNetworks(networks)) }
    }

    /// systemd needs a moment after `docker exec` works before units are up.
    private func waitForSystemd(_ container: String) async throws {
        let docker = try dockerURL()
        for _ in 0..<readinessAttempts {
            let output = try await runner.run(request(docker, ["exec", container, "systemctl", "is-system-running"], timeout: .seconds(5)))
            let state = output.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            if state == "running" || state == "degraded" { return }
            try await Task.sleep(for: readinessInterval)
        }
        throw ContainerServiceError.containerDidNotBecomeReady
    }

    /// Runs a console block in a fresh interactive login shell and compares it with the transcript.
    public func verifyConsoleBlock(_ block: CodeBlock, in container: String) async throws -> [TranscriptVerifier.StepResult] {
        guard let transcript = block.transcript else { return [] }
        let script = TranscriptVerifier.script(for: transcript)
        let output = try await runner.run(request(try dockerURL(), commands.execTranscript(container: container),
                                                  stdin: Data(script.utf8), timeout: .seconds(120)))
        return TranscriptVerifier.results(for: block, stdout: output.stdout)
    }

    /// Removes every managed container, the home volume and the lab network, then starts fresh.
    public func resetEverything() async throws {
        let ids = try await managedContainers().map(\.id)
        if !ids.isEmpty { _ = try await docker(commands.remove(ids)) }
        let volumes = try await docker(commands.listVolumes()).stdout.split(separator: "\n").map(String.init)
        if !volumes.isEmpty { _ = try await docker(commands.removeVolumes(volumes)) }
        let networks = try await docker(commands.listNetworks()).stdout.split(separator: "\n").map(String.init)
        if !networks.isEmpty { _ = try await docker(commands.removeNetworks(networks)) }
        publish(.stopped)
        try await startEnvironment()
    }

    // MARK: - Terminal

    public func terminalLaunch(container: String) throws -> TerminalLaunch {
        let docker = try dockerURL()
        return TerminalLaunch(
            executable: docker,
            arguments: commands.terminal(container: container),
            environment: DockerLocator.environment(for: docker, inheriting: parentEnvironment)
        )
    }

    /// Ends terminal shells that earlier sessions left in `container`. Closing a session's
    /// `docker exec` client doesn't end the shell inside, so without this every reconnect would
    /// leave one running. Call it just before starting a new session: it ends every terminal shell
    /// started directly by `docker exec` (parent PID 0), and leaves tmux panes and simulated
    /// terminals alone.
    public func endDetachedTerminalShells(in container: String) async {
        guard let docker = try? dockerURL() else { return }
        let arguments = commands.execScript(container: container, user: configuration.learnerUser,
                                            workingDirectory: "/", environment: [:])
        let output = try? await runner.run(request(docker, arguments, stdin: Data(Self.endDetachedShellsScript.utf8),
                                                   timeout: .seconds(10)))
        if output?.succeeded != true { Self.log.debug("Couldn't end detached terminal shells in \(container, privacy: .public)") }
    }

    static let endDetachedShellsScript = """
        for pid in $(pgrep -P 0 -x bash); do
            { tr '\\0' '\\n' < "/proc/$pid/environ"; } 2>/dev/null | grep -qx 'LINUXCOURSE_TERMINAL=1' && kill -HUP "$pid"
        done
        exit 0

        """

    // MARK: - Helpers

    private func runScript(
        _ url: URL, lesson: Lesson, exercise: Exercise?, user: String, workingDirectory: String,
        timeout: Duration, container: String? = nil
    ) async throws -> ProcessOutput {
        guard let script = try? Data(contentsOf: url) else { throw ContainerServiceError.scriptMissing(url.lastPathComponent) }
        var environment = ["LESSON_ID": lesson.id, "LEARNER_HOME": configuration.learnerHome, "WORKSPACE": lesson.workspacePath]
        if let exercise { environment["EXERCISE_ID"] = exercise.id }
        let docker = try dockerURL()
        let arguments = commands.execScript(container: container ?? containerName(for: lesson), user: user,
                                            workingDirectory: workingDirectory, environment: environment)
        return try await runner.run(request(docker, arguments, stdin: script, timeout: timeout))
    }

    private func runInline(_ script: String, container: String, user: String, lesson: Lesson) async throws -> ProcessOutput {
        let docker = try dockerURL()
        let arguments = commands.execScript(container: container, user: user, workingDirectory: "/",
                                            environment: ["LESSON_ID": lesson.id])
        return try await runner.run(request(docker, arguments, stdin: Data(script.utf8), timeout: .seconds(30)))
    }

    static func shellQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func dockerURL() throws -> URL {
        guard let url = locator.locate() else { throw ContainerServiceError.dockerNotFound }
        return url
    }

    private func request(_ docker: URL, _ arguments: [String], stdin: Data? = nil, timeout: Duration? = .seconds(120)) -> ProcessRequest {
        ProcessRequest(executable: docker, arguments: arguments,
                       environment: DockerLocator.environment(for: docker, inheriting: parentEnvironment),
                       standardInput: stdin, timeout: timeout)
    }

    static let log = Logger(subsystem: "com.linuxcourse.LinuxCourse", category: "docker")

    /// Runs a docker command and throws if it fails.
    @discardableResult
    private func docker(_ arguments: [String]) async throws -> ProcessOutput {
        Self.log.debug("docker \(arguments.joined(separator: " "), privacy: .public)")
        let output = try await runner.run(request(try dockerURL(), arguments))
        Self.log.debug("→ exit \(output.exitCode, privacy: .public)")
        guard output.succeeded else {
            throw ContainerServiceError.commandFailed(command: arguments.prefix(2).joined(separator: " "),
                                                      exitCode: output.exitCode, stderr: output.stderr.trimmed(to: 600))
        }
        return output
    }

    private func publish(_ state: ContainerState) {
        guard state != lastState else { return }
        lastState = state
        stateContinuation.yield(state)
    }
}

extension String {
    func trimmed(to limit: Int) -> String {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > limit ? String(trimmed.prefix(limit - 1)) + "…" : trimmed
    }
}
