import AppKit
import os

/// Stops the learner container on quit without blocking the main thread: termination is
/// deferred until the async stop finishes (Docker's stop timeout is 3 s).
final class AppDelegate: NSObject, NSApplicationDelegate {
    static var shutdownHandler: (@MainActor () async -> Void)?
    private static let log = Logger(subsystem: "com.linuxcourse.LinuxCourse", category: "lifecycle")

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The app owns a live terminal session and must stop its container on quit, so macOS must
        // not end it silently in the background (automatic or sudden termination).
        ProcessInfo.processInfo.disableAutomaticTermination("Linux Course manages a running Linux environment")
        ProcessInfo.processInfo.disableSuddenTermination()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Self.log.notice("Quitting: stopping the Linux environment first")
        guard let handler = Self.shutdownHandler else { return .terminateNow }
        Self.shutdownHandler = nil
        Task {
            await handler()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
