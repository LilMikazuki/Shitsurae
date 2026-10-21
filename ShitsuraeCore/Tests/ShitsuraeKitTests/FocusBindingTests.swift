import Foundation
import ShitsuraeCore
@testable import ShitsuraeKit
import Testing

@Test @MainActor func aFocusThatEndsPutsBackTheLayoutAppliedBeforeIt() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)

    await r.model.focusWants(r.work, source: .delivery)
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.lastApplied == ["base.app"])
    #expect(r.model.activeLayoutID == r.base)
}

@Test @MainActor
func switchingStraightBetweenTwoFocusesAndEndingReturnsToTheLayoutBeforeTheFirst() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)

    await r.model.focusWants(r.work, source: .delivery)
    await r.model.focusWants(r.personal, source: .delivery)
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.lastApplied == ["base.app"])
    #expect(r.engine.applied.count == 4)
}

@Test @MainActor func aLayoutAppliedByHandDuringAFocusStaysWhenTheFocusEnds() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.apply(id: r.personal)
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.lastApplied == ["personal.app"])
    #expect(r.engine.applied.count == 3)
}

@Test @MainActor func applyingTheFocusLayoutAgainByHandKeepsTheReturn() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.apply(id: r.work)
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.lastApplied == ["base.app"])
}

@Test @MainActor func editingTheFocusLayoutDuringTheFocusDoesNotCancelTheReturn() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    r.model.removeApp(in: r.work, at: 1)
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.lastApplied == ["base.app"])
}

@Test @MainActor
func aLayoutChosenByHandSurvivesAWakeAndARelaunchWhileTheFocusStaysOn() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)
    await r.model.apply(id: r.personal)

    await r.model.focusWants(r.work, source: .wake)
    await r.relaunch().focusWants(r.work, source: .launch)

    #expect(r.lastApplied == ["personal.app"])
    #expect(r.engine.applied.count == 3)
}

@Test @MainActor func theSameFocusDeliveredTwiceAppliesOnce() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)

    await r.model.focusWants(r.work, source: .delivery)
    await r.model.focusWants(r.work, source: .delivery)

    #expect(r.engine.applied.count == 2)
}

@Test @MainActor func aFocusNamingADeletedLayoutChangesNothingWithoutASession() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)

    await r.model.focusWants(UUID(), source: .delivery)

    #expect(r.engine.applied.count == 1)
}

@Test @MainActor func aFocusNamingADeletedLayoutEndsARunningSession() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.focusWants(UUID(), source: .delivery)

    #expect(r.lastApplied == ["base.app"])
}

@Test @MainActor func aFocusSwitchDoesNotMoveTheSettingsWindow() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)

    r.model.page = .layout(r.base)
    await r.model.focusWants(r.work, source: .delivery)
    #expect(r.model.page == .layout(r.base))

    r.model.page = .layout(r.personal)
    await r.model.focusWants(nil, source: .delivery)
    #expect(r.model.page == .layout(r.personal))
}

@Test @MainActor func aFocusAlreadyOnAtLaunchIsAppliedWithoutQuittingApps() async throws {
    let r = try rig(running: ["stray.app"], quits: ["Work"])

    await r.model.focusWants(r.work, source: .launch)

    #expect(r.lastApplied == ["work.app", "kept.app"])
    #expect(r.quitter.quitted.isEmpty)
}

@Test @MainActor func aMissedFocusChangeCaughtAtWakeQuitsAppsLikeADelivery() async throws {
    let r = try rig(running: ["stray.app"], quits: ["Work"])

    await r.model.focusWants(r.work, source: .wake)

    #expect(r.quitter.quitted == ["stray.app"])
}

@Test @MainActor
func aFocusThatEndedWhileShitsuraeWasClosedPutsTheDockBackAtLaunch() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    await r.relaunch().focusWants(nil, source: .launch)

    #expect(r.lastApplied == ["base.app"])
}

@Test @MainActor func endingAFocusQuitsNothing() async throws {
    let r = try rig(quits: ["Base"])
    await r.model.apply(id: r.base)
    r.quitter.launch("anki.app")
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.focusWants(nil, source: .delivery)

    #expect(!r.quitter.quitted.contains("anki.app"))
}

@Test @MainActor func withNoLayoutAppliedBeforeTheFocusTheDockStaysWhenItEnds() async throws {
    let r = try rig()

    await r.model.focusWants(r.work, source: .delivery)
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.engine.applied.count == 1)
}

@Test @MainActor func aFailedFocusApplyIsNotRaisedAgainAtTheNextWake() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    r.engine.applyError = .write(.synchronizeFailed)
    await r.model.focusWants(r.work, source: .delivery)
    let kind = try #require(r.model.alert)
    r.model.dismissAlert(kind)

    await r.model.focusWants(r.work, source: .wake)

    #expect(r.model.alert == nil)
}

@Test @MainActor func aFocusApplyThatFailedStillReturnsWhenTheFocusEnds() async throws {
    let r = try rig()
    await r.model.apply(id: r.base)
    r.engine.applyError = .write(.synchronizeFailed)
    await r.model.focusWants(r.work, source: .delivery)

    r.engine.applyError = nil
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.engine.applied.count == 2)
    #expect(r.lastApplied == ["base.app"])
    #expect(r.model.activeLayoutID == r.base)
}

@Test @MainActor func focusRequestsAreLoggedByLayoutIdNotByName() async throws {
    let r = try rig(workName: "Secret Work")
    await r.model.apply(id: r.base)

    await r.model.focusWants(r.work, source: .delivery)
    await r.model.focusWants(nil, source: .delivery)

    #expect(r.log.messages(.notice, .focus).contains { $0.contains(r.work.uuidString) })
    #expect(!r.log.messages.contains { $0.contains("Secret") })
}

@Test @MainActor
func aFocusChangeThatArrivesDuringARestartIsAppliedOnceTheRestartFinishes() async throws {
    let gate = GatedDockEngine()
    let r = try rig(gated: gate)
    let first = try await startApplyingBase(r)

    await r.model.focusWants(r.work, source: .delivery)
    gate.open()
    await first.value

    #expect(
        gate.applied.map { $0.apps.map(\.bundleId) } == [["base.app"], ["work.app", "kept.app"]]
    )
}

@Test @MainActor func ofSeveralFocusChangesDuringOneRestartOnlyTheLastTakesEffect() async throws {
    let gate = GatedDockEngine()
    let r = try rig(gated: gate)
    let first = try await startApplyingBase(r)

    await r.model.focusWants(r.work, source: .delivery)
    await r.model.focusWants(r.personal, source: .delivery)
    gate.open()
    await first.value

    #expect(gate.applied.map { $0.apps.map(\.bundleId) } == [["base.app"], ["personal.app"]])
}

@Test @MainActor func aLayoutPickedByHandDuringARestartIsStillDropped() async throws {
    let gate = GatedDockEngine()
    let r = try rig(gated: gate)
    let first = try await startApplyingBase(r)

    await r.model.apply(id: r.personal)
    gate.open()
    await first.value

    #expect(gate.applied.map { $0.apps.map(\.bundleId) } == [["base.app"]])
}

@MainActor
private func reopenRig(quits: Set<String> = ["Work"]) throws -> Rig {
    try rig(running: ["stray.app", "other.app", "kept.app"], quits: quits)
}

@Test @MainActor func appsAFocusQuitOpenAgainWhenItEnds() async throws {
    let r = try reopenRig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.focusWants(nil, source: .delivery)

    #expect(r.quitter.opened == ["stray.app", "other.app"])
}

@Test @MainActor func anAppThatRefusedToQuitIsNotOpenedAgain() async throws {
    let r = try reopenRig()
    r.quitter.refusing = ["stray.app"]
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.focusWants(nil, source: .delivery)

    #expect(r.quitter.opened == ["other.app"])
}

@Test @MainActor func anAppAlreadyRunningWhenTheFocusEndsIsNotOpenedTwice() async throws {
    let r = try reopenRig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)
    r.quitter.launch("other.app")

    await r.model.focusWants(nil, source: .delivery)

    #expect(r.quitter.opened == ["stray.app"])
}

@Test @MainActor func aSecondFocusAddsWhatItQuitToTheList() async throws {
    let r = try reopenRig(quits: ["Work", "Personal"])
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)
    await r.model.focusWants(r.personal, source: .delivery)

    await r.model.focusWants(nil, source: .delivery)

    #expect(r.quitter.opened == ["stray.app", "other.app", "kept.app"])
}

@Test @MainActor func whenPuttingTheEarlierLayoutBackFailsTheAppsStillOpen() async throws {
    let r = try reopenRig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)
    r.engine.applyError = .write(.synchronizeFailed)

    await r.model.focusWants(nil, source: .delivery)

    #expect(r.quitter.opened == ["stray.app", "other.app"])
    #expect(r.model.alert != nil)
}

@Test @MainActor func withNoLayoutAppliedBeforeTheFocusTheAppsStillOpen() async throws {
    let r = try reopenRig()
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.focusWants(nil, source: .delivery)

    #expect(r.quitter.opened == ["stray.app", "other.app"])
}

@Test @MainActor func aFocusBoundToTheLayoutAlreadyAppliedStillReopensWhatItQuit() async throws {
    let r = try reopenRig()
    await r.model.apply(id: r.work)
    r.quitter.launch("late.app")
    let work = try #require(r.model.layouts.first { $0.id == r.work })
    r.engine.stateToReturn = work.dockState(skippingMissing: .default)
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.focusWants(nil, source: .delivery)

    #expect(r.quitter.opened == ["late.app"])
}

@Test @MainActor func anAppThatCannotBeOpenedAgainDoesNotStopTheOthers() async throws {
    let r = try reopenRig()
    r.quitter.failToOpen = ["stray.app"]
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    await r.model.focusWants(nil, source: .delivery)

    #expect(r.quitter.opened == ["other.app"])
    #expect(r.log.messages(.error, .focus).contains { $0.contains("stray.app") })
    #expect(r.model.alert == nil)
}

@Test @MainActor func theReopenListSurvivesARelaunch() async throws {
    let r = try reopenRig()
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    await r.relaunch().focusWants(nil, source: .launch)

    #expect(r.quitter.opened == ["stray.app", "other.app"])
}

@Test @MainActor func appsAFocusClosedAreNotOpenedUnderTheNextFocus() async throws {
    let gate = GatedDockEngine(open: true)
    let r = try rig(
        running: ["stray.app", "other.app", "kept.app"], quits: ["Work", "Personal"], gated: gate
    )
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)
    gate.close()
    let ending = Task { await r.model.focusWants(nil, source: .delivery) }
    for _ in 0 ..< 1000 where !r.model.isChangingDock {
        await Task.yield()
    }
    try #require(r.model.isChangingDock)

    await r.model.focusWants(r.personal, source: .delivery)
    gate.open()
    await ending.value
    #expect(r.quitter.opened.isEmpty)

    await r.model.focusWants(nil, source: .delivery)
    #expect(r.quitter.opened == ["stray.app", "other.app", "kept.app"])
}

@Test @MainActor func aLaunchThatCannotReadTheLayoutsKeepsTheFocusSession() async throws {
    let r = try rig()
    defer {
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o755], ofItemAtPath: r.directory.path
        )
    }
    await r.model.apply(id: r.base)
    await r.model.focusWants(r.work, source: .delivery)

    try FileManager.default.setAttributes(
        [.posixPermissions: 0o333], ofItemAtPath: r.directory.path
    )
    let blind = r.relaunch()
    try #require(blind.storeUnavailable)
    await blind.focusWants(r.work, source: .launch)

    try FileManager.default.setAttributes(
        [.posixPermissions: 0o755], ofItemAtPath: r.directory.path
    )
    let next = r.relaunch()
    await next.focusWants(r.work, source: .launch)
    await next.focusWants(nil, source: .delivery)

    #expect(r.lastApplied == ["base.app"])
}

@Test @MainActor func aFocusNamingADeletedLayoutIsReportedOnce() async throws {
    let r = try rig()
    let gone = UUID()

    await r.model.focusWants(gone, source: .delivery)
    await r.model.focusWants(gone, source: .wake)

    #expect(r.log.messages(.notice, .focus).count { $0.contains("no longer exists") } == 1)
}
