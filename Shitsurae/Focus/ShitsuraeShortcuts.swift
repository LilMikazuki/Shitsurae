import AppIntents
import ShitsuraeKit

struct ShitsuraeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ApplyLayoutIntent(),
            phrases: [
                "Apply \(\.$layout) in \(.applicationName)",
                "Switch my Dock to \(\.$layout) with \(.applicationName)"
            ],
            shortTitle: "Apply Dock Layout",
            systemImageName: "dock.rectangle"
        )
    }
}

@MainActor
final class ShortcutPhraseRefresher {
    private struct Phrase: Equatable {
        let id: UUID
        let name: String
    }

    private let model: AppModel
    private var phrases: [Phrase]?

    init(model: AppModel) {
        self.model = model
        watch()
    }

    private func watch() {
        let current = withObservationTracking {
            model.layouts.map { Phrase(id: $0.id, name: $0.name) }
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.watch()
            }
        }
        guard current != phrases else { return }
        phrases = current
        ShitsuraeShortcuts.updateAppShortcutParameters()
    }
}
