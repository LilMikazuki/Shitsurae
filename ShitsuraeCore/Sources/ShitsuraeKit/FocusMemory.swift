import Foundation

public enum FocusWish: Codable, Equatable, Sendable {
    case layout(UUID)
    case nothing
}

public enum FocusSource: String, Sendable {
    case delivery
    case launch
    case wake
}

public struct ReopenableApp: Codable, Equatable, Sendable {
    public var bundleId: String
    public var url: URL

    public init(bundleId: String, url: URL) {
        self.bundleId = bundleId
        self.url = url
    }
}

public struct FocusSession: Codable, Equatable, Sendable {
    public var returnLayoutID: UUID?
    public var layoutID: UUID
    public var reopen: [ReopenableApp]

    public init(returnLayoutID: UUID?, layoutID: UUID, reopen: [ReopenableApp]) {
        self.returnLayoutID = returnLayoutID
        self.layoutID = layoutID
        self.reopen = reopen
    }
}

public struct FocusMemory: Codable, Equatable, Sendable {
    public var lastHandled: FocusWish?
    public var session: FocusSession?

    public init(lastHandled: FocusWish? = nil, session: FocusSession? = nil) {
        self.lastHandled = lastHandled
        self.session = session
    }
}

public struct FocusMemoryStore: Sendable {
    private nonisolated(unsafe) let defaults: UserDefaults

    private static let key = "focusMemory"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var memory: FocusMemory {
        get {
            guard let stored = defaults.string(forKey: Self.key),
                  let memory = try? JSONDecoder().decode(FocusMemory.self, from: Data(stored.utf8))
            else { return FocusMemory() }
            return memory
        }
        nonmutating set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            defaults.set(String(decoding: data, as: UTF8.self), forKey: Self.key)
        }
    }
}
