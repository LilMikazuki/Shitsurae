import Foundation
import ShitsuraeCore
@testable import ShitsuraeKit
import Testing

func rigAppDirectory(for bundleId: String) -> String {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("shitsurae-focus-apps")
        .appendingPathComponent("\(bundleId).app")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url.path
}

func rigLayout(_ name: String, order: Int, apps: [String], quits: Bool) -> DockLayout {
    DockLayout(
        order: order,
        name: name,
        apps: apps.map { DockApp(path: rigAppDirectory(for: $0), bundleId: $0, label: $0) },
        settings: DockSettings(),
        quitsOtherApps: quits
    )
}

@MainActor
struct Rig {
    let model: AppModel
    let directory: URL
    let engine: FakeDockEngine
    let quitter: FakeAppQuitter
    let log: RecordingEventLog
    let base: UUID
    let work: UUID
    let personal: UUID
    let relaunch: @MainActor () -> AppModel

    var lastApplied: [String]? {
        engine.applied.last?.apps.map(\.bundleId)
    }
}

@MainActor
func rig(
    running: Set<String> = [],
    quits: Set<String> = [],
    workName: String = "Work",
    gated: GatedDockEngine? = nil
) throws -> Rig {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("shitsurae-focus-\(UUID().uuidString)")
    let store = LayoutStore(directory: directory)
    let base = rigLayout("Base", order: 0, apps: ["base.app"], quits: quits.contains("Base"))
    let work = rigLayout(
        workName, order: 1, apps: ["work.app", "kept.app"], quits: quits.contains("Work")
    )
    let personal = rigLayout(
        "Personal", order: 2, apps: ["personal.app"], quits: quits.contains("Personal")
    )
    try store.saveAll([base, work, personal])

    let defaults = temporaryDefaults()
    let engine = FakeDockEngine()
    let quitter = FakeAppQuitter(running: running)
    let log = RecordingEventLog()
    let make: @MainActor () -> AppModel = {
        let model = AppModel(
            store: store,
            switcher: SwitchService(engine: gated ?? engine),
            marker: ActiveLayoutMarker(defaults: defaults),
            shortcuts: ShortcutRecorder(hotkeys: InMemoryHotkeys()),
            quitter: quitter,
            focus: FocusMemoryStore(defaults: defaults),
            log: log
        )
        model.reload()
        return model
    }
    return Rig(
        model: make(),
        directory: directory,
        engine: engine,
        quitter: quitter,
        log: log,
        base: base.id,
        work: work.id,
        personal: personal.id,
        relaunch: make
    )
}

@MainActor
func startApplyingBase(_ r: Rig) async throws -> Task<Void, Never> {
    let first = Task { await r.model.apply(id: r.base) }
    for _ in 0 ..< 1000 where !r.model.isChangingDock {
        await Task.yield()
    }
    try #require(r.model.isChangingDock)
    return first
}
