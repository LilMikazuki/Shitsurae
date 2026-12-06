import AppIntents
import ShitsuraeKit

struct LayoutEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Dock Layout"
    static let defaultQuery = LayoutEntityQuery()

    let id: UUID
    let name: String

    init(_ layout: DockLayout) {
        id = layout.id
        name = layout.name
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct LayoutEntityQuery: EntityQuery {
    @Dependency private var model: AppModel

    func entities(for identifiers: [UUID]) async throws -> [LayoutEntity] {
        let model = model
        return await MainActor.run {
            model.layouts.filter { identifiers.contains($0.id) }.map(LayoutEntity.init)
        }
    }

    func suggestedEntities() async throws -> [LayoutEntity] {
        let model = model
        return await MainActor.run { model.layouts.map(LayoutEntity.init) }
    }
}
