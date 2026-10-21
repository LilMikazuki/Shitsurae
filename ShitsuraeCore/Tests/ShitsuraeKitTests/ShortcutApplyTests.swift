import Foundation
import ShitsuraeCore
@testable import ShitsuraeKit
import Testing

@MainActor
private func letWaitersQueue() async {
    for _ in 0 ..< 20 {
        await Task.yield()
    }
}

@Test @MainActor func aShortcutApplyReportsSuccessAndMovesTheMark() async throws {
    let r = try rig()

    let result = await r.model.applyForShortcut(id: r.work)

    #expect(result == .applied)
    #expect(r.model.activeLayoutID == r.work)
}

@Test @MainActor func aShortcutApplyOfTheLayoutAlreadyHeldSucceeds() async throws {
    let r = try rig()
    await r.model.apply(id: r.work)
    let work = try #require(r.model.layouts.first { $0.id == r.work })
    r.engine.stateToReturn = work.dockState(skippingMissing: .default)

    let result = await r.model.applyForShortcut(id: r.work)

    #expect(result == .alreadyHeld)
}

@Test @MainActor func aShortcutApplyDuringADockChangeWaitsAndThenApplies() async throws {
    let gate = GatedDockEngine()
    let r = try rig(gated: gate)
    let first = try await startApplyingBase(r)

    let shortcut = Task { await r.model.applyForShortcut(id: r.work) }
    await letWaitersQueue()
    gate.open()
    await first.value

    #expect(await shortcut.value == .applied)
    #expect(
        gate.applied.map { $0.apps.map(\.bundleId) } == [["base.app"], ["work.app", "kept.app"]]
    )
}

@Test @MainActor func twoShortcutAppliesRunOneAfterTheOther() async throws {
    let gate = GatedDockEngine()
    let r = try rig(gated: gate)
    let first = try await startApplyingBase(r)

    let one = Task { await r.model.applyForShortcut(id: r.work) }
    await letWaitersQueue()
    let two = Task { await r.model.applyForShortcut(id: r.personal) }
    await letWaitersQueue()
    gate.open()
    await first.value
    _ = await (one.value, two.value)

    #expect(
        gate.applied.map { $0.apps.map(\.bundleId) }
            == [["base.app"], ["work.app", "kept.app"], ["personal.app"]]
    )
}

@Test @MainActor
func aShortcutAndAFocusRequestThatWaitRunInTheOrderTheyArrived() async throws {
    let gate = GatedDockEngine()
    let r = try rig(gated: gate)
    let first = try await startApplyingBase(r)

    let shortcut = Task { await r.model.applyForShortcut(id: r.personal) }
    await letWaitersQueue()
    await r.model.focusWants(r.work, source: .delivery)
    gate.open()
    await first.value
    _ = await shortcut.value

    #expect(
        gate.applied.map { $0.apps.map(\.bundleId) }
            == [["base.app"], ["personal.app"], ["work.app", "kept.app"]]
    )
}

@Test @MainActor func aShortcutApplyOfADeletedLayoutTouchesNothing() async throws {
    let r = try rig()

    let result = await r.model.applyForShortcut(id: UUID())

    #expect(result == .unknownLayout)
    #expect(r.engine.applied.isEmpty)
}

@Test @MainActor func aFailedShortcutApplyRaisesNoAlert() async throws {
    let r = try rig()
    r.engine.applyError = .write(.synchronizeFailed)

    let result = await r.model.applyForShortcut(id: r.work)

    #expect(result == .failed(.writeFailed))
    #expect(r.model.alert == nil)
}

@Test @MainActor func aShortcutApplyDoesNotMoveTheSettingsWindow() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    r.model.page = .layout(r.base)

    _ = await r.model.applyForShortcut(id: r.work)

    #expect(r.model.page == .layout(r.base))
}

@Test @MainActor func aShortcutApplyEndsAFocusSession() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    _ = await r.model.applyForShortcut(id: r.personal)
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.lastApplied == ["personal.app"])
}

@Test @MainActor
func aShortcutThatArrivesAsAFocusEndsIsNotUndoneByTheAppsTheFocusReopens() async throws {
    let gate = GatedDockEngine(open: true)
    let r = try rig(running: ["stray.app", "work.app"], quits: ["Work", "Personal"], gated: gate)
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)
    gate.close()
    let ending = Task { await r.model.focusWants(nil, source: .delivery) }
    for _ in 0 ..< 1000 where !r.model.isChangingDock {
        await Task.yield()
    }
    try #require(r.model.isChangingDock)

    let shortcut = Task { await r.model.applyForShortcut(id: r.personal) }
    await letWaitersQueue()
    gate.open()
    await ending.value

    #expect(await shortcut.value == .applied)
    #expect(r.model.activeLayoutID == r.personal)
    #expect(r.quitter.runningBundleIds().isDisjoint(with: ["stray.app", "work.app"]))
}

@Test @MainActor
func aFocusThatTurnsOnBehindAWaitingShortcutIsNotUndoneByIt() async throws {
    let gate = GatedDockEngine()
    let r = try rig(gated: gate)
    let first = try await startApplyingBase(r)

    await r.model.focusWants(r.work, source: .delivery)
    let shortcut = Task { await r.model.applyForShortcut(id: r.base) }
    await letWaitersQueue()
    await r.model.focusWants(r.personal, source: .delivery)
    gate.open()
    await first.value
    _ = await shortcut.value

    #expect(r.model.activeLayoutID == r.personal)
}
