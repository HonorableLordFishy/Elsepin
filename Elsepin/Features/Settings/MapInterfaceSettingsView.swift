import SwiftUI

struct MapInterfaceSettingsView: View {
    @EnvironmentObject private var preferences: SessionPreferences
    @State private var expandedGroups: Set<MapControlGroup> = []
    @State private var previewState = MapInterfaceContext.running
    @State private var help: OptionalMapControl?
    @State private var namingPreset = false
    @State private var renamingPreset = false
    @State private var presetName = ""
    @State private var confirmingDelete = false

    private var layout: MapInterfacePreferences { preferences.mapInterface }
    private var isCustom: Bool { layout.selection.id != MapLayoutPreset.minimal.id }

    var body: some View {
        List {
            Section {
                Toggle("Minimize UI", isOn: $preferences.mapInterface.isMinimized)
                    .accessibilityIdentifier("mapInterface.enabled")
                Picker("Layout preset", selection: $preferences.mapInterface.selectedID) {
                    Text(MapLayoutPreset.minimal.name).tag(MapLayoutPreset.minimal.id)
                    ForEach(layout.presets) { preset in Text(preset.name).tag(preset.id) }
                }
                .accessibilityIdentifier("mapInterface.preset")
            }.elsepinSettingsRows()

            Section {
                Button("New preset", systemImage: "plus") {
                    renamingPreset = false
                    presetName = ""
                    namingPreset = true
                }.elsepinRowAction().accessibilityIdentifier("mapInterface.newPreset")
                if isCustom {
                    Button("Rename preset", systemImage: "pencil") {
                        renamingPreset = true
                        presetName = layout.selection.name
                        namingPreset = true
                    }.elsepinRowAction().accessibilityIdentifier("mapInterface.renamePreset")
                    Button("Delete preset", systemImage: "trash", role: .destructive) {
                        confirmingDelete = true
                    }.elsepinRowAction(destructive: true).accessibilityIdentifier("mapInterface.deletePreset")
                }
            }.elsepinSettingsRows()

            Section {
                ForEach(MapControlGroup.allCases) { group in
                    DisclosureGroup(isExpanded: expansion(for: group)) {
                        ForEach(group.controls) { control in
                            HStack(spacing: 8) {
                                Toggle(control.title, isOn: option(for: control))
                                    .accessibilityIdentifier("mapInterface.option.\(control.rawValue)")
                                Button { help = control } label: {
                                    Image(systemName: "info.circle").frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("About \(control.title)")
                                .accessibilityIdentifier("mapInterface.help.\(control.rawValue)")
                            }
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
                    ForEach(MapInterfaceContext.allCases) { state in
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
        .alert(help?.title ?? "", isPresented: Binding(get: { help != nil }, set: { if !$0 { help = nil } })) {
            Button("OK", role: .cancel) { help = nil }
        } message: { Text(help?.help ?? "") }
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

private struct MapPresetPreview: View {
    let preset: MapLayoutPreset
    let state: MapInterfaceContext
    @EnvironmentObject private var preferences: SessionPreferences

    var body: some View {
        VStack(spacing: 0) {
            if state.onRoute {
                Label("Connected · \(state.rawValue)", systemImage: "checkmark.circle.fill")
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(8)
            }
            map
            VStack(alignment: .leading, spacing: 7) {
                if shows(.details) {
                    Label("Harbor loop", systemImage: "figure.run").font(.caption.weight(.semibold))
                }
                if shows(.progress) {
                    ProgressView(value: 0.42)
                }
                if state.onRoute {
                    HStack(spacing: 6) {
                        previewAction(state.action, icon: state.actionIcon)
                        previewAction("Stop spoofing", icon: "stop.fill")
                    }
                } else if state == .prepared {
                    HStack {
                        previewAction("Start route", icon: "play.fill")
                        Image(systemName: "xmark").font(.caption)
                    }
                }
                if shows(.shortcuts) {
                    HStack(spacing: 12) {
                        ForEach(preferences.panelShortcuts) { item in
                            Label(item == .pause ? state.action : item.title,
                                  systemImage: item == .pause ? state.actionIcon : item.icon)
                        }
                    }.font(.caption2).frame(maxWidth: .infinity)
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
                if state != .idle { context.stroke(route, with: .color(ElsepinTheme.accent), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)) }
                let marker = point(0.34, 0.59)
                let bounds = CGRect(x: marker.x - 5, y: marker.y - 5, width: 10, height: 10)
                context.fill(Path(ellipseIn: bounds), with: .color(ElsepinTheme.accent))
                context.stroke(Path(ellipseIn: bounds), with: .color(.white), lineWidth: 2)
            }
            VStack(alignment: .leading, spacing: 5) {
                if shows(.directions) {
                    chip(shows(.search) ? "Turn left · Search" : "Turn left", icon: "arrow.turn.up.left")
                } else if shows(.search) { chip("Where to?", icon: "magnifyingglass") }
                MapToolbarLayout(spacing: 4) {
                    symbolRow([(.edit, "pencil"), (.layers, "square.3.layers.3d"),
                               (.draw, "pencil.tip"), (.favorite, "star"), (.vpn, "shield")])
                    if shows(.scale), let segment = MapDistanceLegend.measure(widthMeters: 900,
                        viewportPoints: 300, metric: preferences.speedUnit == .kilometersPerHour) {
                        MapScaleLabel(segment: segment).fixedSize()
                    }
                    HStack(spacing: 4) {
                        if shows(.jump) && state == .recentJump {
                            chip("Undo", icon: "arrow.uturn.backward")
                        }
                        symbolRow([(.jump, "arrowshape.turn.up.right"), (.overview, "arrow.up.left.and.arrow.down.right"),
                                   (.follow, "location.north.line")])
                    }.layoutValue(key: TrailingMapTools.self, value: true)
                }
                if shows(.jumpHint) && state != .recentJump { chip("Hold route to jump", icon: "info.circle") }
                Spacer(minLength: 0)
            }.padding(8)
        }
        .frame(height: 174)
    }

    private func shows(_ control: OptionalMapControl) -> Bool {
        #if ELSEPIN_TUNNEL_SIGNING_CHECK
        let vpn = preferences.showVPNShortcut
        #else
        let vpn = false
        #endif
        return preset.controls.contains(control.rawValue) && state.permits(control, vpnShortcut: vpn)
            && (control != .jumpHint || state != .recentJump)
    }

    private var summary: String {
        ((state.onRoute ? [state.action, "Stop spoofing"] : state == .prepared ? ["Start route"] : []) + ["Map, Library and Settings"]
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
