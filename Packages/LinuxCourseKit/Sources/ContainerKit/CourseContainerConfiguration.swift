import Foundation
import CourseKit

/// Names, labels and limits for every Docker resource the app manages (ARCHITECTURE.md §4).
public struct CourseContainerConfiguration: Sendable, Equatable {
    public static let managedLabel = "com.linuxcourse.managed=true"
    public static let managedFilter = "label=com.linuxcourse.managed=true"

    public var imageRepository = "linuxcourse/course"
    /// First 12 hex characters of the SHA-256 over `Docker/`, computed at build time.
    public var imageVersion: String
    public var learnerContainer = "linuxcourse-learner"
    public var peerContainer = "linuxcourse-peer"
    public var homeVolume = "linuxcourse-home"
    public var labNetwork = "linuxcourse-net"
    public var hostname = "linuxcourse"
    public var learnerUser = "learner"
    public var learnerHome = "/home/learner"
    public var memory = "1g"
    public var cpus = "2"
    public var pidsLimit = 512
    /// Folder holding the Dockerfile and build context.
    public var buildContext: URL

    public init(imageVersion: String, buildContext: URL) {
        self.imageVersion = imageVersion
        self.buildContext = buildContext
    }

    public var imageReference: String { "\(imageRepository):\(imageVersion)" }

    public func labContainerName(_ lab: LabKind) -> String { "linuxcourse-lab-\(lab.rawValue)" }
}

public enum ContainerRole: String, Sendable {
    case learner, lab, peer, verify
}
