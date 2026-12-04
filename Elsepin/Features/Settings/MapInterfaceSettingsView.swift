import SwiftUI

struct MapInterfaceSettingsView: View {
    @EnvironmentObject private var preferences: SessionPreferences
    @State private var expandedGroups: Set<MapControlGroup> = []
    @State private var previewState = MapPresetPreviewState.running
    @State private var namingPreset = false
    @State private var renamingPreset = false
    @State private var presetName = ""
    @State private var confirmingDelete = false

    private var layout: MapInterfacePreferences { preferences.mapInterface }
    private var isCustom: Bool { layout.selection.id != MapLayoutPreset.minimal.id }

    var body: some View {
        List {
            Section {
                Picker("Layout preset", selection: $preferences.mapInterface.selectedID) {
                    Text(MapLayoutPreset.minimal.name).tag(MapLayoutPreset.minimal.id)
                    ForEach(layout.presets) { preset in Text(preset.name).tag(preset.id) }
                }
                .accessibilityIdentifier("mapInterface.preset")
                Toggle("Minimize UI", isOn: $preferences.mapInterface.isMinimized)
                    .accessibilityIdentifier("mapInterface.enabled")
            }.elsepinSettingsRows()

            Section {
                Button("New preset", systemImage: "plus") {
                    renamingPreset = false
                    presetName = ""
                    namingPreset = true
                }.accessibilityIdentifier("mapInterface.newPreset")
                if isCustom {
                    Button("Rename preset", systemImage: "pencil") {
                        renamingPreset = true
                        presetName = layout.selection.name
                        namingPreset = true
                    }.accessibilityIdentifier("mapInterface.renamePreset")
                    Button("Delete preset", systemImage: "trash", role: .destructive) {
                        confirmingDelete = true
                    }.accessibilityIdentifier("mapInterface.deletePreset")
                }
            }.elsepinSettingsRows()

            Section {
                ForEach(MapControlGroup.allCases) { group in
                    DisclosureGroup(isExpanded: expansion(for: group)) {
                        ForEach(group.controls) { control in
                            Toggle(control.title, isOn: option(for: control))
                                .accessibilityIdentifier("mapInterface.option.\(control.rawValue)")
                        }
                    } label: {
                        Text(group.rawValue)
                            .accessibilityIdentifier("mapInterface.group.\(group)")
                    }
                }
            } header: {
                Text("Map controls")
            } footer: {
                if !isCustom { Text("Turning on a control creates an editable copy of Minimal.") }
            }.elsepinSettingsRows()

            Section {
                Picker("Preview state", selection: $previewState) {
                    ForEach(MapPresetPreviewState.allCases) { state in
                        Text(state.rawValue).tag(state)
                    }
                }
                .accessibilityIdentifier("mapInterface.previewState")
                MapPresetPreview(preset: layout.selection, state: previewState)
            } header: {
                Text("Route preview")
            } footer: {
                Text("The sample shows the selected preset even when Minimize UI is off.")
            }.elsepinSettingsRows()
        }
        .elsepinSettingsScreen()
        .loggedNavigationTitle("Minimize UI")
        .navigationBarTitleDisplayMode(.inline)
        .loggedAlert(renamingPreset ? "Rename preset" : "New preset", isPresented: $namingPreset) {
            TextField("Preset name", text: $presetName)
                .accessibilityIdentifier("mapInterface.presetName")
            Button(renamingPreset ? "Save" : "Create") {
                if renamingPreset { preferences.mapInterface.renameSelection(presetName) }
                else { preferences.mapInterface.addPreset(named: presetName) }
            }.disabled(presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .loggedAlert("Delete \(layout.selection.name)?", isPresented: $confirmingDelete) {
            Button("Delete", role: .destructive) { preferences.mapInterface.deleteSelection() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Minimal will become the selected preset.")
        }
    }

    private func expansion(for group: MapControlGroup) -> Binding<Bool> {
        Binding(get: { expandedGroups.contains(group) }, set: { expanded in
            if expanded { expandedGroups.insert(group) }
            else { expandedGroups.remove(group) }
        })
    }

    private func option(for control: OptionalMapControl) -> Binding<Bool> {
        Binding(get: { layout.selection.controls.contains(control.rawValue) }, set: {
            preferences.mapInterface.set(control, visible: $0)
        })
    }
}

private enum MapPresetPreviewState: String, CaseIterable, Identifiable {
    case running = "Running", paused = "Paused"
    var id: Self { self }
    var action: String { self == .paused ? "Resume" : "Pause" }
    var actionIcon: String { self == .paused ? "play.fill" : "pause.fill" }
}

private struct MapPresetPreview: View {
    let preset: MapLayoutPreset
    let state: MapPresetPreviewState

    var body: some View {
        VStack(spacing: 0) {
            Label("Connected · \(state.rawValue)", systemImage: "checkmark.circle.fill")
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(8)
            map
            VStack(alignment: .leading, spacing: 7) {
                if shows(.details) {
                    Label("Harbor loop", systemImage: "figure.run").font(.caption.weight(.semibold))
                }
                if shows(.progress) {
                    ProgressView(value: 0.42)
                }
                if shows(.shortcuts) {
                    HStack(spacing: 12) {
                        Image(systemName: "speedometer")
                        Image(systemName: "star")
                    }.font(.caption)
                }
                HStack(spacing: 6) {
                    previewAction(state.action, icon: state.actionIcon)
                    previewAction("Stop spoofing", icon: "stop.fill")
                }
                Divider()
                HStack {
                    tab("Map", icon: "map.fill")
                    tab("Library", icon: "books.vertical")
                    tab("Settings", icon: "gearshape")
                }
            }.padding(8)
        }
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.18)) }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Route preview, \(state.rawValue.lowercased())")
        .accessibilityValue(Text(summary))
        .accessibilityIdentifier("mapInterface.preview")
    }

    private var map: some View {
        ZStack {
            Canvas { context, size in
                let land = Path(CGRect(origin: .zero, size: size))
                context.fill(land, with: .color(Color(uiColor: .tertiarySystemGroupedBackground)))
                func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    CGPoint(x: x * size.width, y: y * size.height)
                }
                var water = Path()
                water.move(to: point(0.72, 0))
                water.addQuadCurve(to: point(0.69, 1), control: point(0.52, 0.56))
                water.addLine(to: point(1, 1))
                water.addLine(to: point(1, 0))
                water.closeSubpath()
                context.fill(water, with: .color(.cyan.opacity(0.22)))
                var streets = Path()
                let rows: [CGFloat] = [0.2, 0.4, 0.6, 0.8]
                let columns: [CGFloat] = [0.12, 0.28, 0.44]
                for y in rows {
                    streets.move(to: point(0, y))
                    streets.addLine(to: point(0.62, y - 0.08))
                }
                for x in columns {
                    streets.move(to: point(x, 0))
                    streets.addLine(to: point(x + 0.12, 1))
                }
                context.stroke(streets, with: .color(.secondary.opacity(0.25)), lineWidth: 2)
                var route = Path()
                route.addLines([point(0.19, 0.78), point(0.34, 0.59), point(0.34, 0.39),
                                point(0.53, 0.34), point(0.50, 0.20)])
                context.stroke(route, with: .color(ElsepinTheme.accent), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                let marker = point(0.34, 0.59)
                let bounds = CGRect(x: marker.x - 5, y: marker.y - 5, width: 10, height: 10)
                context.fill(Path(ellipseIn: bounds), with: .color(ElsepinTheme.accent))
                context.stroke(Path(ellipseIn: bounds), with: .color(.white), lineWidth: 2)
            }
            VStack(alignment: .leading, spacing: 5) {
                if shows(.search) { chip("Search", icon: "magnifyingglass") }
                if shows(.directions) { chip("Turn left", icon: "arrow.turn.up.left") }
                HStack(alignment: .top) {
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 5) {
                        symbolRow([(.edit, "pencil"), (.layers, "square.3.layers.3d"),
                                   (.draw, "pencil.tip"), (.favorite, "star"), (.vpn, "shield")])
                        symbolRow([(.follow, "location.north.line"), (.overview, "point.topleft.down.to.point.bottomright.curvepath")])
                    }
                }
                Spacer(minLength: 4)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 5) {
                        if shows(.jumpHint) { chip("Tap a route point", icon: "info.circle") }
                        if shows(.scale) { chip("100 m", icon: "ruler") }
                    }
                    Spacer(minLength: 0)
                    if shows(.jump) { chip("Jump", icon: "arrowshape.turn.up.right") }
                }
            }.padding(8)
        }
        .frame(height: 174)
    }

    private func shows(_ control: OptionalMapControl) -> Bool { preset.controls.contains(control.rawValue) }

    private var summary: String {
        ([state.action, "Stop spoofing", "Map, Library and Settings"]
            + OptionalMapControl.allCases.filter { shows($0) }.map(\.title)).joined(separator: ", ")
    }

    private func symbolRow(_ items: [(OptionalMapControl, String)]) -> some View {
        HStack(spacing: 4) {
            ForEach(items.indices, id: \.self) { index in
                if shows(items[index].0) {
                    Image(systemName: items[index].1)
                        .font(.caption2)
                        .frame(width: 24, height: 24)
                        .background(.regularMaterial, in: .circle)
                }
            }
        }
    }

    private func chip(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(.regularMaterial, in: .capsule)
    }

    private func previewAction(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.caption2.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(ElsepinTheme.accent.opacity(0.12), in: .capsule)
    }

    private func tab(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.caption2)
            .frame(maxWidth: .infinity)
    }
}
