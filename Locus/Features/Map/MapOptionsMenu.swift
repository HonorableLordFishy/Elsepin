import MapKit
import SwiftUI

struct MapOptionsMenu: View {
    @Binding var isPresented: Bool
    @EnvironmentObject private var session: SpoofSession

    var body: some View {
        Button { isPresented = true } label: {
            Image(systemName: "square.3.layers.3d")
                .font(.system(size: 20))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Map options")
        .sheet(isPresented: $isPresented) {
            MapOptionsSheet(usage: session.journey != nil || session.joystickActive ? .moving : .held,
                            mode: session.travelMode, mapStyle: $session.mapStyleIndex)
        }
    }
}

private struct MapOptionsSheet: View {
    @State var usage: MapLocationSymbol.Usage
    let mode: TravelMode
    @Binding var mapStyle: Int
    @EnvironmentObject private var preferences: SessionPreferences
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize

    private var selection: MapLocationSymbol {
        usage == .moving ? preferences.movingLocationSymbol : preferences.heldLocationSymbol
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Location icon") {
                    Picker("Location icon", selection: $usage) {
                        Text("Held").tag(MapLocationSymbol.Usage.held)
                        Text("Moving").tag(MapLocationSymbol.Usage.moving)
                    }
                    .pickerStyle(.segmented)
                    icons
                }
                Section("Map appearance") {
                    Picker("Map style", selection: $mapStyle) {
                        Text("Standard").tag(0)
                        Text("Satellite").tag(2)
                        Text("Satellite + labels").tag(1)
                    }
                    Toggle("Saved pins", isOn: $preferences.showSavedPinsOnMap)
                    Toggle("Named areas", isOn: $preferences.showNamedAreasOnMap)
                }
            }
            .navigationTitle("Map options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private var icons: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: textSize.isAccessibilitySize ? 220 : 115))], spacing: 8) {
            ForEach(MapLocationSymbol.allCases) { symbol in
                Button {
                    if usage == .moving { preferences.movingLocationSymbol = symbol }
                    else { preferences.heldLocationSymbol = symbol }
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
