import AppKit
import Foundation

public protocol AppQuitting: Sendable {
    func runningBundleIds() -> Set<String>
    @discardableResult func quit(bundleIds: Set<String>) -> [ReopenableApp]
    func open(_ app: ReopenableApp) async throws
}

public struct WorkspaceAppQuitter: AppQuitting {
    public init() {}

    public func runningBundleIds() -> Set<String> {
        Set(quittable().compactMap(\.bundleIdentifier))
    }

    @discardableResult
    public func quit(bundleIds: Set<String>) -> [ReopenableApp] {
        var asked: [ReopenableApp] = []
        for app in quittable() {
            guard let id = app.bundleIdentifier, bundleIds.contains(id) else { continue }
            app.terminate()
            if let url = app.bundleURL {
                asked.append(ReopenableApp(bundleId: id, url: url))
            }
        }
        return asked
    }

    public func open(_ app: ReopenableApp) async throws {
        guard let url = Self.location(of: app) else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: app.url.path])
        }
        let options = NSWorkspace.OpenConfiguration()
        options.activates = false
        let _: Void = try await withCheckedThrowingContinuation { continuation in
            NSWorkspace.shared.openApplication(at: url, configuration: options) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    static func location(
        of app: ReopenableApp,
        exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) },
        locate: (String)
            -> URL? = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
    ) -> URL? {
        exists(app.url.path) ? app.url : locate(app.bundleId)
    }

    /// Finder has no quit item of its own, and the agents behind the menu bar
    /// were never in the Dock to begin with.
    private func quittable() -> [NSRunningApplication] {
        let mine = Bundle.main.bundleIdentifier
        return NSWorkspace.shared.runningApplications.filter {
            Self.isQuittable(bundleId: $0.bundleIdentifier, policy: $0.activationPolicy, mine: mine)
        }
    }

    static func isQuittable(
        bundleId: String?,
        policy: NSApplication.ActivationPolicy,
        mine: String?
    ) -> Bool {
        guard let bundleId, policy == .regular else { return false }
        return bundleId != mine && bundleId != finder
    }

    private static let finder = "com.apple.finder"
}
