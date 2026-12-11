import MapKit
import SwiftUI
import UIKit

/// Filter unrelated parent updates before constructing the sheet's contents.
struct MapOptionsMenu: View, Equatable {
    @Environment(\.dynamicTypeSize) private var textSize
    @Binding var isPresented: Bool
    @Binding private var mapStyle: Int
    private let initialUsage: MapLocationSymbol.Usage
    private let mode: TravelMode
    private let presentationSnapshot: Bool
    private let mapStyleSnapshot: Int

    init(isPresented: Binding<Bool>, initialUsage: MapLocationSymbol.Usage,
         mode: TravelMode, mapStyle: Binding<Int>) {
        self._isPresented = isPresented
        self._mapStyle = mapStyle
        self.initialUsage = initialUsage
        self.mode = mode
        self.presentationSnapshot = isPresented.wrappedValue
        self.mapStyleSnapshot = mapStyle.wrappedValue
    }

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        // Stored values matter: both live Bindings can point at the new value.
        lhs.presentationSnapshot == rhs.presentationSnapshot
            && lhs.initialUsage == rhs.initialUsage
            && lhs.mode == rhs.mode
            && lhs.mapStyleSnapshot == rhs.mapStyleSnapshot
    }

    var body: some View {
        Button { isPresented = true } label: {
            Image(systemName: "square.3.layers.3d")
                .font(.system(size: 20))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Map options")
        .sheet(isPresented: $isPresented) {
            MapOptionsSheet(usage: initialUsage, mode: mode, mapStyle: $mapStyle)
                .dynamicTypeSize(textSize)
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
    @ScaledMetric(relativeTo: .subheadline) private var tileWidth: CGFloat = 82
    @ScaledMetric(relativeTo: .subheadline) private var tileLabelHeight: CGFloat = 40
    @ScaledMetric(relativeTo: .title3) private var glyphHeight: CGFloat = 26

    private var accent: Color { ElsepinPalette.color(.accent, style: preferences.visualStyle) }

    private var selection: MapLocationSymbol {
        usage == .moving ? preferences.movingLocationSymbol : preferences.heldLocationSymbol
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if textSize.isAccessibilitySize {
                        usagePicker.pickerStyle(.menu)
                    } else {
                        MarkerUsageSegments(selection: $usage)
                            .frame(maxWidth: .infinity)
                    }
                    HStack(spacing: 14) {
                        LocationMarkerBadge(icon: selection.icon(travelMode: mode), style: preferences.visualStyle)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(usage == .moving ? "Route or joystick marker" : "Held location marker")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(selection.title)
                                .font(.headline)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("map.iconPreview")
                    icons
                } header: {
                    Text("Location marker")
                } footer: {
                    Text("Automatic uses the icon for your travel mode.")
                }.elsepinSettingsRows()
                Section("Map appearance") {
                    Picker("Map style", selection: $mapStyle) {
                        Text("Standard").tag(0)
                        Text("Satellite").tag(2)
                        Text("Satellite + names").tag(1)
                    }
                }.elsepinSettingsRows()
                Section {
                    Toggle("Saved pins", isOn: $preferences.showSavedPinsOnMap)
                    Toggle("Named areas", isOn: $preferences.showNamedAreasOnMap)
                } header: {
                    Text("Smart")
                } footer: {
                    Text("Saved pins appear as you zoom in.")
                }.elsepinSettingsRows()
            }
            .elsepinSettingsScreen()
            .navigationTitle("Map options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private var usagePicker: some View {
        Picker("Location icon", selection: $usage) {
            Text("When stopped").tag(MapLocationSymbol.Usage.held)
            Text("While moving").tag(MapLocationSymbol.Usage.moving)
        }
    }

    private var icons: some View {
        let columns = textSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: tileWidth), spacing: 8)]
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(MapLocationSymbol.allCases) { symbol in
                let selected = selection == symbol
                Button {
                    if usage == .moving { preferences.movingLocationSymbol = symbol }
                    else { preferences.heldLocationSymbol = symbol }
                    dismiss()
                } label: {
                    let layout = textSize.isAccessibilitySize
                        ? AnyLayout(HStackLayout(spacing: 12))
                        : AnyLayout(VStackLayout(spacing: 6))
                    layout {
                        Image(systemName: symbol.icon(travelMode: mode))
                            .font(.title3.weight(.medium))
                            .frame(height: glyphHeight)
                            .accessibilityHidden(true)
                        Text(symbol.title).font(.subheadline)
                            .multilineTextAlignment(textSize.isAccessibilitySize ? .leading : .center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minHeight: textSize.isAccessibilitySize ? nil : tileLabelHeight, alignment: .top)
                    }
                    .padding(.horizontal, textSize.isAccessibilitySize ? 14 : 4)
                    .padding(.vertical, 10)
                    .padding(.trailing, textSize.isAccessibilitySize ? 28 : 0)
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: textSize.isAccessibilitySize ? .leading : .center)
                    .background(selected ? accent.opacity(0.14) : Color.secondary.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 12))
                    .overlay(alignment: textSize.isAccessibilitySize ? .trailing : .topTrailing) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill").font(.caption.weight(.bold))
                                .foregroundStyle(accent)
                                .padding(4).accessibilityHidden(true)
                        }
                    }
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

struct LocationMarkerBadge: View {
    let icon: String
    let style: ElsepinVisualStyle
    var isLastKnown = false

    var body: some View {
        Image(systemName: icon)
            .font(.headline)
            .foregroundStyle(isLastKnown ? Color.white : ElsepinPalette.color(.onAccent, style: style))
            .frame(width: 38, height: 38)
            .background(isLastKnown ? Color(uiColor: .darkGray) : ElsepinPalette.color(.accent, style: style), in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 3))
            .shadow(radius: 3)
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

/// Keep the native tracking control alive while the underlying route updates.
private struct MarkerUsageSegments: UIViewRepresentable {
    @Binding var selection: MapLocationSymbol.Usage

    @MainActor
    final class Coordinator: NSObject {
        var selection: Binding<MapLocationSymbol.Usage>

        init(selection: Binding<MapLocationSymbol.Usage>) {
            self.selection = selection
        }

        @objc func selectUsage(_ control: UISegmentedControl) {
            switch control.selectedSegmentIndex {
            case 0: selection.wrappedValue = .held
            case 1: selection.wrappedValue = .moving
            default: break
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeUIView(context: Context) -> UISegmentedControl {
        let control = UISegmentedControl(items: [String(localized: "When stopped"), String(localized: "While moving")])
        control.accessibilityLabel = String(localized: "Location icon")
        control.addTarget(context.coordinator, action: #selector(Coordinator.selectUsage(_:)), for: .valueChanged)
        control.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return control
    }

    func updateUIView(_ control: UISegmentedControl, context: Context) {
        context.coordinator.selection = $selection
        let index = selection == .held ? 0 : 1
        if control.selectedSegmentIndex != index {
            control.selectedSegmentIndex = index
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? {
        let size = uiView.intrinsicContentSize
        return CGSize(width: proposal.width ?? size.width, height: max(44, size.height))
    }
}
