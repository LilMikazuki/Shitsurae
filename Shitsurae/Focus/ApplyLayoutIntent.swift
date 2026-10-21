import AppIntents
import ShitsuraeKit

struct ApplyLayoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Apply Dock Layout"
    static let description = IntentDescription("Switches your Dock to a saved Shitsurae layout.")
    static let supportedModes: IntentModes = .background

    static var parameterSummary: some ParameterSummary {
        Summary("Apply \(\.$layout)")
    }

    @Parameter(title: "Layout")
    var layout: LayoutEntity

    @Dependency private var model: AppModel

    func perform() async throws -> some IntentResult {
        switch await model.applyForShortcut(id: layout.id) {
        case .applied, .alreadyHeld:
            return .result()
        case .unknownLayout:
            throw ShortcutFailure(message: "That layout no longer exists.")
        case let .failed(reason):
            throw ShortcutFailure(message: "\(reason.title). \(reason.message)")
        }
    }
}

struct ShortcutFailure: Error, CustomLocalizedStringResourceConvertible {
    let message: String

    var localizedStringResource: LocalizedStringResource {
        "\(message)"
    }
}
