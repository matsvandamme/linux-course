import Foundation
import Synchronization
@testable import ContainerKit

/// Records requests and answers them from a handler keyed on the docker sub-command.
final class MockProcessRunner: ProcessRunning {
    typealias Handler = @Sendable (ProcessRequest) -> ProcessOutput

    private let state: Mutex<(requests: [ProcessRequest], handler: Handler)>

    init(_ handler: @escaping Handler = { _ in ProcessOutput(exitCode: 0) }) {
        state = Mutex(([], handler))
    }

    var requests: [ProcessRequest] { state.withLock { $0.requests } }
    var argumentLists: [[String]] { requests.map(\.arguments) }

    func setHandler(_ handler: @escaping Handler) { state.withLock { $0.handler = handler } }

    func run(_ request: ProcessRequest) async throws -> ProcessOutput {
        let handler = state.withLock { state in
            state.requests.append(request)
            return state.handler
        }
        return handler(request)
    }

    func stream(_ request: ProcessRequest) -> AsyncThrowingStream<ProcessEvent, any Error> {
        let output = state.withLock { state in
            state.requests.append(request)
            return state.handler(request)
        }
        return AsyncThrowingStream { continuation in
            for line in output.stdout.split(separator: "\n", omittingEmptySubsequences: false) where !line.isEmpty {
                continuation.yield(.stderr(String(line)))
            }
            continuation.yield(.exited(output.exitCode))
            continuation.finish()
        }
    }
}

/// A scripted Docker engine: tracks containers, volumes and networks the way the CLI would report them.
final class FakeDocker: Sendable {
    struct Container: Sendable { var id: String; var name: String; var running: Bool; var version: String; var labelled: Bool }
    struct World: Sendable {
        var containers: [Container] = []
        var volumes: [String: Bool] = [:]   // name → labelled
        var networks: [String: Bool] = [:]
        var images: [String] = []
        var execExitCode: Int32 = 0
        var execStdout = ""
        var execStderr = ""
        var nextID = 1
    }

    let world: Mutex<World>

    init(_ world: World = World()) {
        self.world = Mutex(world)
    }

    func handle(_ request: ProcessRequest) -> ProcessOutput {
        let a = request.arguments
        return world.withLock { w -> ProcessOutput in
            switch (a.first, a.dropFirst().first) {
            case ("version", _):
                return ProcessOutput(exitCode: 0, stdout: #"{"Client":{"Version":"29.1.0"},"Server":{"Version":"29.1.0"}}"#)
            case ("image", "ls"):
                return ProcessOutput(exitCode: 0, stdout: w.images.map { ref in
                    let parts = ref.split(separator: ":")
                    return #"{"Repository":"\#(parts[0])","Tag":"\#(parts[1])"}"#
                }.joined(separator: "\n"))
            case ("container", "ls"):
                return ProcessOutput(exitCode: 0, stdout: w.containers.filter(\.labelled).map { c in
                    #"{"ID":"\#(c.id)","Names":"\#(c.name)","State":"\#(c.running ? "running" : "exited")","Labels":"com.linuxcourse.managed=true,com.linuxcourse.image-version=\#(c.version)"}"#
                }.joined(separator: "\n"))
            case ("volume", "ls"):
                if a.contains(where: { $0.hasPrefix("label=com.linuxcourse.verify-run") }) { return ProcessOutput(exitCode: 0, stdout: "") }
                return ProcessOutput(exitCode: 0, stdout: w.volumes.filter(\.value).keys.sorted().joined(separator: "\n"))
            case ("network", "ls") where a.contains(where: { $0.hasPrefix("label=com.linuxcourse.verify-run") }):
                return ProcessOutput(exitCode: 0, stdout: "")
            case ("network", "ls"):
                return ProcessOutput(exitCode: 0, stdout: w.networks.filter(\.value).keys.sorted().joined(separator: "\n"))
            case ("volume", "inspect"), ("network", "inspect"), ("container", "inspect"):
                let name = a.last!
                let exists = a[0] == "volume" ? w.volumes[name] != nil
                    : a[0] == "network" ? w.networks[name] != nil
                    : w.containers.contains { $0.name == name }
                return ProcessOutput(exitCode: exists ? 0 : 1, stdout: exists ? "{}" : "", stderr: exists ? "" : "Error: No such object")
            case ("volume", "create"):
                w.volumes[a.last!] = true
                return ProcessOutput(exitCode: 0, stdout: a.last! + "\n")
            case ("network", "create"):
                w.networks[a.last!] = true
                return ProcessOutput(exitCode: 0, stdout: "netid\n")
            case ("run", _):
                let name = a[a.firstIndex(of: "--name")! + 1]
                if a.contains("systemctl") { return ProcessOutput(exitCode: 0, stdout: "running\n") }
                let version = a.first { $0.hasPrefix("com.linuxcourse.image-version=") }!.split(separator: "=").last.map(String.init)!
                let id = "c\(w.nextID)"
                w.nextID += 1
                w.containers.append(.init(id: id, name: name, running: true, version: version, labelled: true))
                return ProcessOutput(exitCode: 0, stdout: id + "\n")
            case ("container", "start"):
                if let i = w.containers.firstIndex(where: { $0.id == a.last! }) { w.containers[i].running = true }
                return ProcessOutput(exitCode: 0)
            case ("container", "stop"):
                if let i = w.containers.firstIndex(where: { $0.id == a.last! }) { w.containers[i].running = false }
                return ProcessOutput(exitCode: 0)
            case ("container", "rm"):
                let ids = Set(a.dropFirst(4))
                w.containers.removeAll { ids.contains($0.id) }
                return ProcessOutput(exitCode: 0)
            case ("volume", "rm"):
                for name in a.dropFirst(2) { w.volumes[name] = nil }
                return ProcessOutput(exitCode: 0)
            case ("network", "rm"):
                for name in a.dropFirst(2) { w.networks[name] = nil }
                return ProcessOutput(exitCode: 0)
            case ("exec", _):
                if a.contains("true") && a.count == 3 { return ProcessOutput(exitCode: 0) }
                if a.contains("systemctl") { return ProcessOutput(exitCode: 0, stdout: "running\n") }
                return ProcessOutput(exitCode: w.execExitCode, stdout: w.execStdout, stderr: w.execStderr)
            default:
                return ProcessOutput(exitCode: 1, stdout: "", stderr: "unexpected \(a)")
            }
        }
    }
}
