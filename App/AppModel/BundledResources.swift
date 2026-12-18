import ContainerKit
import Foundation

/// Locates the course content and Docker build context bundled in the app.
enum BundledResources {
    static var content: URL? { Bundle.main.url(forResource: "Content", withExtension: nil) }
    static var dockerContext: URL? { Bundle.main.url(forResource: "Docker", withExtension: nil) }

    static func containerConfiguration() throws -> CourseContainerConfiguration {
        guard let docker = dockerContext else { throw CocoaError(.fileNoSuchFile) }
        return CourseContainerConfiguration(imageVersion: try ImageVersion.compute(contextDirectory: docker), buildContext: docker)
    }
}
