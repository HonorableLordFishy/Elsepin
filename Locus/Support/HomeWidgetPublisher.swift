import Foundation
import WidgetKit

@MainActor
enum HomeWidgetPublisher {
    static let unavailableMessage = "Saved-location widgets need shared App Group access. This installation doesn't provide it. Check your signer's app-extension and App Group support."
    private static var reportedMissingAccess = false
    private static let placeIDsKey = "locus.widget.placeIDs"
    static var available: Bool { container != nil }
    private static var container: URL? { WidgetLibrary.containerURL }
    static func resetSharedData() throws {
        // A build without an accessible app group cannot have written this data.
        guard let container else { return }
        let file = container.appendingPathComponent(WidgetLibrary.filename)
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        WidgetCenter.shared.reloadAllTimelines()
    }
    private static func loadPlaceIDs() -> WidgetPlaceIDMap {
        WidgetPlaceIDMap(AppDataWorkspace.defaults.dictionary(forKey: placeIDsKey) as? [String: String] ?? [:])
    }
    private static func savePlaceIDs(_ ids: WidgetPlaceIDMap) {
        if ids.hasChanges { AppDataWorkspace.defaults.set(ids.values, forKey: placeIDsKey) }
    }
    static func placeID(_ place: SavedPlace) -> UUID {
        var ids = loadPlaceIDs()
        let id = ids.id(for: place.id)
        savePlaceIDs(ids)
        return id
    }
    /// Keep configured widget shortcuts attached when an editor moves a pin.
    /// Call only after collision validation and before publishing the new list.
    static func relocatePlaceID(from oldID: String, to newID: String) {
        guard oldID != newID else { return }
        var ids = loadPlaceIDs()
        ids.relocate(from: oldID, to: newID)
        savePlaceIDs(ids)
    }
    static func place(for id: UUID, among places: [SavedPlace]) -> SavedPlace? {
        let ids = loadPlaceIDs().values
        return places.first { ids[$0.id] == id.uuidString }
    }
    static func choices(places: [SavedPlace], trips: [SavedTrip]) -> [WidgetLibraryItem] {
        var ids = loadPlaceIDs()
        let all = choices(places: places, trips: trips, ids: &ids)
        savePlaceIDs(ids)
        return all
    }
    private static func choices(places: [SavedPlace], trips: [SavedTrip],
                                ids: inout WidgetPlaceIDMap) -> [WidgetLibraryItem] {
        places.map { WidgetLibraryItem(id: ids.id(for: $0.id), title: $0.displayName, kind: "place") } +
            trips.map { WidgetLibraryItem(id: $0.id, title: $0.name, kind: "trip") }
    }
    @discardableResult
    static func publish(places: [SavedPlace], trips: [SavedTrip]) -> String? {
        guard !AppDataWorkspace.shared.isDemo else { return nil }
        var ids = loadPlaceIDs()
        ids.retain(Set(places.map(\.id)))
        guard let container else {
            savePlaceIDs(ids)
            if !reportedMissingAccess {
                reportedMissingAccess = true
                DeveloperLogStore.shared.record("widget_storage_unavailable", ["shared_container": "missing"])
            }
            return unavailableMessage
        }
        let all = choices(places: places, trips: trips, ids: &ids)
        savePlaceIDs(ids)
        let selected = AppDataWorkspace.defaults.stringArray(forKey: "locus.widget.selected")
        let items = selected.map { ids in ids.compactMap { id in all.first { $0.id.uuidString == id } } } ?? Array(all.prefix(4))
        let primary = AppDataWorkspace.defaults.string(forKey: "locus.widget.primary").flatMap(UUID.init(uuidString:))
        let snapshot = WidgetLibrary(items: Array(items.prefix(4)), primaryID: primary, availableItems: all)
        guard snapshot.valid else { return "Couldn't prepare the widget's saved items." }
        do {
            let data = try JSONEncoder().encode(snapshot)
            let file = container.appendingPathComponent(WidgetLibrary.filename)
            if (try? Data(contentsOf: file)) == data { return nil }
            try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            WidgetCenter.shared.reloadTimelines(ofKind: "LocusFavorite")
            WidgetCenter.shared.reloadTimelines(ofKind: "LocusLibrary")
            WidgetCenter.shared.reloadTimelines(ofKind: "ShiftLocation")
            return nil
        } catch { return "Couldn't update the Home Screen widgets. Open Elsepin and try again." }
    }
}
