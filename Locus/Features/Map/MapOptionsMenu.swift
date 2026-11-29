import MapKit
import SwiftUI

/// Display choices only: never changes saved data, area naming or route movement.
struct MapOptionsMenu: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var preferences: SessionPreferences

    @State private var editingIcon: MapLocationSymbol.Usage?

    var body: some View {
        Menu {
            Section("Saved items") {
                Toggle("Pins", isOn: $preferences.showSavedPinsOnMap)
                Toggle("Areas", isOn: $preferences.showNamedAreasOnMap)
            }
            Section("Location icons") {
                Button("Held location icon") { editingIcon = .held }
                Button("Moving location icon") { editingIcon = .moving }
            }
            Picker("Map style", selection: $session.mapStyleIndex) {
                Text("Standard").tag(0)
                Text("Satellite").tag(2)
                Text("Satellite + labels").tag(1)
            }
        } label: {
            Image(systemName: "square.3.layers.3d")
                .font(.system(size: 20))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Map options")
        .accessibilityHint("Choose location icons, visible items and map style")
        .sheet(item: $editingIcon) { usage in
            LocationIconSheet(usage: usage, mode: session.travelMode,
                              selection: usage == .moving ? $preferences.movingLocationSymbol : $preferences.heldLocationSymbol)
        }
    }
}

private struct LocationIconSheet: View {
    let usage: MapLocationSymbol.Usage
    let mode: TravelMode
    @Binding var selection: MapLocationSymbol
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: textSize.isAccessibilitySize ? 220 : 115))], spacing: 8) {
                    ForEach(MapLocationSymbol.allCases) { symbol in
                        Button {
                            selection = symbol
                            dismiss()
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: symbol.icon(travelMode: mode))
                                    .font(.title2)
                                    .accessibilityHidden(true)
                                Text(symbol.title).font(.subheadline).multilineTextAlignment(.center)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, minHeight: 64)
                            .background(.quaternary.opacity(selection == symbol ? 1 : 0), in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(symbol.title)
                        .accessibilityAddTraits(selection == symbol ? .isSelected : [])
                        .accessibilityIdentifier("map.icon.\(symbol.rawValue)")
                    }
                }
                .padding()
            }
            .navigationTitle(usage == .moving ? "Moving location icon" : "Held location icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

/// Build polygon geometry only when the saved area list changes, not on route ticks.
/// Let MapKit render the cached overlays in the visible map region.
struct SavedMapArea: Identifiable {
    let id: UUID
    let polygon: MKPolygon

    init(_ area: NamedArea) {
        id = area.id
        let coordinates = area.points.map(\.coordinate)
        polygon = MKPolygon(coordinates: coordinates, count: coordinates.count)
    }
}
