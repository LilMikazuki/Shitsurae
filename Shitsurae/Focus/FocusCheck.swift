import AppIntents
import AppKit
import ShitsuraeKit

@MainActor
enum FocusCheck {
    static func run(_ model: AppModel, source: FocusSource) async {
        do {
            let current = try await LayoutFocusFilter.current
            await model.focusWants(current.layout?.id, source: source)
        } catch {
            SystemEventLog().record(
                .error, .focus, "Reading the current Focus at \(source.rawValue) failed: \(error)"
            )
        }
    }
}

@MainActor
final class WakeObserver {
    private var token: (any NSObjectProtocol)?

    init(model: AppModel) {
        token = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak model] _ in
            Task { @MainActor in
                guard let model else { return }
                await FocusCheck.run(model, source: .wake)
            }
        }
    }
}
