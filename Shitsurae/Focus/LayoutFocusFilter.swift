import AppIntents
import ShitsuraeKit

struct LayoutFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Switch Dock Layout"
    static let description: IntentDescription? = """
    Switches your Dock to the layout you pick while this Focus is on, and puts the earlier \
    layout back when it ends.
    """

    @Parameter(title: "Layout")
    var layout: LayoutEntity?

    @Dependency private var model: AppModel

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(layout?.name ?? "No layout")")
    }

    func perform() async throws -> some IntentResult {
        let id = layout?.id
        let model = model
        Task { @MainActor in
            await model.focusWants(id, source: .delivery)
        }
        return .result()
    }
}
