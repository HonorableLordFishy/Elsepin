import Foundation

enum MapControlGroup: String, CaseIterable, Identifiable {
    case navigation = "Search and directions", tools = "Map tools", camera = "Camera"
    case jumps = "Jump controls", panel = "Route panel"
    var id: Self { self }
    var controls: [OptionalMapControl] { OptionalMapControl.allCases.filter { $0.group == self } }
}

enum OptionalMapControl: String, CaseIterable, Identifiable {
    case search, directions, edit, layers, draw, favorite, vpn, follow, overview, scale
    case jump, jumpHint, details, progress, shortcuts
    var id: Self { self }
    var group: MapControlGroup {
        switch self {
        case .search, .directions: return .navigation
        case .edit, .layers, .draw, .favorite, .vpn: return .tools
        case .follow, .overview, .scale: return .camera
        case .jump, .jumpHint: return .jumps
        case .details, .progress, .shortcuts: return .panel
        }
    }
    var title: String {
        switch self {
        case .search: return "Place search"
        case .directions: return "Turn directions"
        case .edit: return "Route editor"
        case .layers: return "Map options"
        case .draw: return "Draw a route"
        case .favorite: return "Favorite"
        case .vpn: return "VPN shortcut"
        case .follow: return "Follow and orientation"
        case .overview: return "Route overview"
        case .scale: return "Distance scale"
        case .jump: return "Jump and undo"
        case .jumpHint: return "Jump hint"
        case .details: return "Route details"
        case .progress: return "Route progress"
        case .shortcuts: return "Panel shortcuts"
        }
    }
}

struct MapLayoutPreset: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    // Unknown option IDs survive a round trip through an older app.
    var controls: Set<String>
    static let minimal = Self(id: "minimal", name: "Minimal", controls: [])
}

struct MapInterfacePreferences: Codable, Equatable {
    static let defaultsKey = "locus.mapInterface"
    var isMinimized = false
    var selectedID = MapLayoutPreset.minimal.id
    var presets: [MapLayoutPreset] = []

    var selection: MapLayoutPreset {
        presets.first { $0.id == selectedID } ?? .minimal
    }
    func shows(_ control: OptionalMapControl) -> Bool {
        !isMinimized || selection.controls.contains(control.rawValue)
    }
    mutating func addPreset(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let copy = MapLayoutPreset(id: UUID().uuidString, name: trimmed, controls: selection.controls)
        presets.append(copy)
        selectedID = copy.id
    }
    mutating func renameSelection(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = presets.firstIndex(where: { $0.id == selectedID }) else { return }
        presets[index].name = trimmed
    }
    mutating func deleteSelection() {
        presets.removeAll { $0.id == selectedID }
        selectedID = MapLayoutPreset.minimal.id
    }
    mutating func set(_ control: OptionalMapControl, visible: Bool) {
        guard selection.controls.contains(control.rawValue) != visible else { return }
        if selection.id == MapLayoutPreset.minimal.id { addPreset(named: "My layout") }
        guard let index = presets.firstIndex(where: { $0.id == selectedID }) else { return }
        if visible { presets[index].controls.insert(control.rawValue) }
        else { presets[index].controls.remove(control.rawValue) }
    }

    private enum CodingKeys: String, CodingKey { case isMinimized, selectedID, presets }
    init() {}
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isMinimized = try values.decodeIfPresent(Bool.self, forKey: .isMinimized) ?? false
        var ids: Set<String> = [MapLayoutPreset.minimal.id]
        let decoded = try values.decodeIfPresent([MapLayoutPreset].self, forKey: .presets) ?? []
        presets = decoded.filter { !$0.id.isEmpty && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && ids.insert($0.id).inserted }
        let requested = try? values.decode(String.self, forKey: .selectedID)
        selectedID = requested.flatMap { ids.contains($0) ? $0 : nil } ?? MapLayoutPreset.minimal.id
    }
}
