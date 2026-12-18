import Foundation
import CourseKit

/// Where a container lives: its home volume, its network and any extra labels.
public struct ContainerPlacement: Sendable, Equatable {
    public var volume: String
    public var network: String?
    public var extraLabels: [String]

    public init(volume: String, network: String? = nil, extraLabels: [String] = []) {
        self.volume = volume
        self.network = network
        self.extraLabels = extraLabels
    }
}

/// Pure builders for every `docker` argument vector the app uses. Keeping them pure makes the
/// safety rules (labels on everything, label-filtered listings, no `--privileged`) unit-testable.
public struct DockerCommands: Sendable {
    public var configuration: CourseContainerConfiguration

    public init(configuration: CourseContainerConfiguration) {
        self.configuration = configuration
    }

    static let managed = CourseContainerConfiguration.managedLabel
    static let filter = CourseContainerConfiguration.managedFilter
    public static let verifyRunLabel = "com.linuxcourse.verify-run"

    static let systemdEntrypoint = "/usr/local/lib/linuxcourse/systemd-entrypoint.sh"
    static let peerEntrypoint = "/usr/local/lib/linuxcourse/peer-start.sh"

    public var learnerPlacement: ContainerPlacement {
        ContainerPlacement(volume: configuration.homeVolume, network: nil)
    }

    public func version() -> [String] { ["version", "--format", "{{json .}}"] }

    public func listImages() -> [String] {
        ["image", "ls", "--filter", Self.filter, "--format", "{{json .}}"]
    }

    public func build() -> [String] {
        [
            "build", "--progress=plain",
            "--label", Self.managed,
            "--label", "com.linuxcourse.image-version=\(configuration.imageVersion)",
            "--tag", configuration.imageReference,
            "--file", configuration.buildContext.appending(path: "Dockerfile").path,
            configuration.buildContext.path,
        ]
    }

    public func listContainers(extraFilters: [String] = []) -> [String] {
        ["container", "ls", "--all", "--no-trunc", "--filter", Self.filter]
            + extraFilters.flatMap { ["--filter", $0] } + ["--format", "{{json .}}"]
    }

    public func listVolumes(extraFilters: [String] = []) -> [String] {
        ["volume", "ls", "--filter", Self.filter] + extraFilters.flatMap { ["--filter", $0] } + ["--format", "{{.Name}}"]
    }

    public func listNetworks(extraFilters: [String] = []) -> [String] {
        ["network", "ls", "--filter", Self.filter] + extraFilters.flatMap { ["--filter", $0] } + ["--format", "{{.Name}}"]
    }

    /// Read-only existence probe used to detect name conflicts with unlabelled resources.
    public func inspect(kind: String, name: String) -> [String] {
        [kind, "inspect", "--format", "{{json .}}", name]
    }

    public func createVolume(_ name: String, extraLabels: [String] = []) -> [String] {
        ["volume", "create", "--label", Self.managed] + extraLabels.flatMap { ["--label", $0] } + [name]
    }

    public func createNetwork(_ name: String, extraLabels: [String] = []) -> [String] {
        ["network", "create", "--label", Self.managed] + extraLabels.flatMap { ["--label", $0] } + [name]
    }

    /// `docker run` for the learner container or a lab. Never adds `--privileged` or host namespaces.
    public func run(lab: LabKind, name: String, role: ContainerRole, placement: ContainerPlacement) -> [String] {
        var args = [
            "run", "--detach",
            "--name", name,
            "--hostname", configuration.hostname,
            "--label", Self.managed,
            "--label", "com.linuxcourse.role=\(role.rawValue)",
            "--label", "com.linuxcourse.image-version=\(configuration.imageVersion)",
        ]
        args += placement.extraLabels.flatMap { ["--label", $0] }
        args += ["--mount", "type=volume,src=\(placement.volume),dst=\(configuration.learnerHome)"]
        if lab != .standard { args += ["--label", "com.linuxcourse.lab=\(lab.rawValue)"] }

        switch lab {
        case .limits, .sysAdmin:
            args += ["--memory", "256m", "--cpus", "0.5", "--pids-limit", "64"]
        default:
            args += ["--memory", configuration.memory, "--cpus", configuration.cpus, "--pids-limit", String(configuration.pidsLimit)]
        }
        if lab.hasPeer, let network = placement.network {
            args += ["--network", network]
        }
        for capability in lab.permittedCapabilities.sorted() {
            args += ["--cap-add", capability.rawValue]
        }
        if lab == .systemd {
            // systemd must be PID 1 and needs a writable cgroup tree; the entrypoint remounts it
            // read-write (what CAP_SYS_ADMIN is for) and execs /sbin/init.
            args += ["--cgroupns=private", "--tmpfs", "/run", "--tmpfs", "/run/lock", "--tty",
                     "--env", "container=docker", "--stop-signal", "SIGRTMIN+3",
                     "--entrypoint", Self.systemdEntrypoint]
        }
        // Otherwise the image's entrypoint (tini) is PID 1 and reaps orphaned processes.
        args.append(configuration.imageReference)
        return args
    }

    /// The peer container for networking lessons: SSH, a website and DNS for course.test.
    public func runPeer(name: String, network: String, role: ContainerRole, extraLabels: [String] = []) -> [String] {
        ["run", "--detach", "--name", name, "--hostname", "peer",
         "--label", Self.managed, "--label", "com.linuxcourse.role=\(role.rawValue)",
         "--label", "com.linuxcourse.image-version=\(configuration.imageVersion)"]
            + extraLabels.flatMap { ["--label", $0] }
            + ["--network", network, "--network-alias", "peer",
               "--memory", "256m", "--pids-limit", "128",
               "--entrypoint", Self.peerEntrypoint, configuration.imageReference]
    }

    public func start(_ id: String) -> [String] { ["container", "start", id] }
    public func stop(_ id: String) -> [String] { ["container", "stop", "--time", "3", id] }
    public func remove(_ ids: [String]) -> [String] { ["container", "rm", "--force", "--volumes=false"] + ids }
    public func removeVolumes(_ names: [String]) -> [String] { ["volume", "rm"] + names }
    public func removeNetworks(_ names: [String]) -> [String] { ["network", "rm"] + names }

    /// Runs a script piped on stdin as `user` inside `container`.
    public func execScript(container: String, user: String, workingDirectory: String, environment: [String: String]) -> [String] {
        var args = ["exec", "--interactive", "--user", user, "--workdir", workingDirectory]
        for key in environment.keys.sorted() {
            args += ["--env", "\(key)=\(environment[key]!)"]
        }
        return args + [container, "bash", "-s"]
    }

    public func readinessProbe(container: String) -> [String] {
        ["exec", container, "true"]
    }

    /// Runs a console block's script as the learner in an interactive login shell, like the terminal.
    public func execTranscript(container: String) -> [String] {
        ["exec", "--interactive", "--user", configuration.learnerUser, "--workdir", configuration.learnerHome]
            + loginEnvironment + ["--env", "TERM=xterm-256color", container, "bash", "-lic", "source /dev/stdin"]
    }

    /// What login(1) would set but `docker exec` doesn't.
    var loginEnvironment: [String] {
        ["--env", "USER=\(configuration.learnerUser)", "--env", "LOGNAME=\(configuration.learnerUser)"]
    }

    /// The interactive terminal session (ARCHITECTURE.md §10).
    public func terminal(container: String) -> [String] {
        [
            "exec", "--interactive", "--tty",
            "--user", configuration.learnerUser,
            "--workdir", configuration.learnerHome,
        ] + loginEnvironment + [
            "--env", "TERM=xterm-256color",
            "--env", "COLORTERM=truecolor",
            "--env", "LINUXCOURSE_TERMINAL=1",
            container, "bash", "-l",
        ]
    }
}
