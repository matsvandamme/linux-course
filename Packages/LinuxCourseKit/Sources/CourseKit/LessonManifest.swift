import Foundation

/// The decoded form of a lesson's `lesson.json`.
public struct LessonManifest: Sendable, Codable, Equatable {
    public var schemaVersion: Int
    public var id: String
    public var title: String
    public var level: Level
    public var module: String
    public var prerequisites: [String]
    public var estimatedMinutes: Int
    public var environment: EnvironmentRequirement
    public var sources: [LessonSource]
    public var exercises: [Exercise]

    public static let supportedSchemaVersion = 1

    /// The slug part of the id (`shell-basics.meet-the-shell` → `meet-the-shell`).
    public var slug: String {
        String(id.split(separator: ".", maxSplits: 1).last ?? Substring(id))
    }
}

public struct EnvironmentRequirement: Sendable, Codable, Equatable {
    public var lab: LabKind
    public var capabilities: [Capability]

    public init(lab: LabKind = .standard, capabilities: [Capability] = []) {
        self.lab = lab
        self.capabilities = capabilities
    }

    public static let standard = EnvironmentRequirement()
}

/// The container profiles described in ARCHITECTURE.md §8.
public enum LabKind: String, Sendable, Codable, CaseIterable {
    case standard
    case net
    case limits
    case netAdmin = "net-admin"
    case sysAdmin = "sys-admin"
    case systemd
    /// Network namespaces, veth pairs, bridges and NAT: needs both NET_ADMIN and SYS_ADMIN.
    case netLab = "net-lab"

    /// Capabilities a lab of this kind is allowed to declare.
    public var permittedCapabilities: Set<Capability> {
        switch self {
        case .standard, .net, .limits: []
        case .netAdmin: [.netAdmin]
        case .sysAdmin, .systemd: [.sysAdmin]
        case .netLab: [.netAdmin, .sysAdmin]
        }
    }

    /// Whether the lab runs next to a peer container on a private network.
    public var hasPeer: Bool { self == .net || self == .netAdmin || self == .netLab }
}

/// Linux capabilities a lesson may request. Anything else is rejected by the parser.
public enum Capability: String, Sendable, Codable, CaseIterable, Comparable {
    case netAdmin = "NET_ADMIN"
    case sysAdmin = "SYS_ADMIN"

    public static func < (lhs: Capability, rhs: Capability) -> Bool { lhs.rawValue < rhs.rawValue }
}

public struct LessonSource: Sendable, Codable, Equatable {
    public var title: String
    public var url: URL?

    public init(title: String, url: URL? = nil) {
        self.title = title
        self.url = url
    }
}

public struct Exercise: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var prompt: String
    public var hints: [String]
    public var setup: String?
    public var solution: String
    public var check: String
    public var timeoutSeconds: Int

    public init(
        id: String, title: String, prompt: String, hints: [String],
        setup: String? = nil, solution: String, check: String, timeoutSeconds: Int = 10
    ) {
        self.id = id
        self.title = title
        self.prompt = prompt
        self.hints = hints
        self.setup = setup
        self.solution = solution
        self.check = check
        self.timeoutSeconds = timeoutSeconds
    }
}
