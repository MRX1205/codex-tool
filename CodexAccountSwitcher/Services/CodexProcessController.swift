import AppKit
import Foundation

protocol CodexProcessControlling {
    func isRunning(bundleIdentifier: String) -> Bool
    func terminateIfRunning(bundleIdentifier: String, timeout: TimeInterval) async throws
    func relaunch(appURL: URL) throws
}

final class CodexProcessController: CodexProcessControlling {
    func isRunning(bundleIdentifier: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    func terminateIfRunning(bundleIdentifier: String, timeout: TimeInterval = 12) async throws {
        let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
        guard !runningApps.isEmpty else { return }

        for app in runningApps {
            _ = app.terminate()
        }

        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty {
                return
            }
            try await Task.sleep(for: .milliseconds(250))
        }

        throw AppError.processTerminationTimedOut
    }

    func relaunch(appURL: URL) throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { _, error in
            if let error {
                fputs("Failed to relaunch Codex: \(error)\n", stderr)
            }
        }
    }
}
