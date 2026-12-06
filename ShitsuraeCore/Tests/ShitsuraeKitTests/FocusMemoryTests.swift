import Foundation
@testable import ShitsuraeKit
import Testing

@Test func aFocusSessionIsRememberedByTheNextStore() {
    let defaults = temporaryDefaults()
    let session = FocusSession(
        returnLayoutID: UUID(),
        layoutID: UUID(),
        reopen: [ReopenableApp(bundleId: "a.app", url: URL(fileURLWithPath: "/Applications/A.app"))]
    )
    FocusMemoryStore(defaults: defaults).memory = FocusMemory(
        lastHandled: .nothing,
        session: session
    )

    #expect(
        FocusMemoryStore(defaults: defaults).memory
            == FocusMemory(lastHandled: .nothing, session: session)
    )
}

@Test func unreadableFocusMemoryReadsAsEmpty() {
    let defaults = temporaryDefaults()
    defaults.set("{ not json", forKey: "focusMemory")

    #expect(FocusMemoryStore(defaults: defaults).memory == FocusMemory())
}
