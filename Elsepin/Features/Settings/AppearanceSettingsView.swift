import SwiftUI

struct AppearanceSettingsView: View {
    @EnvironmentObject private var preferences: SessionPreferences
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    var body: some View {
        List {
            layoutSection
            Section {
                ForEach(ElsepinVisualStyle.allCases) { style in
                    Button { preferences.visualStyle = style } label: {
                        HStack(spacing: 12) {
                            if !typeSize.isAccessibilitySize { StyleSwatch(style: style) }
                            VStack(alignment: .leading, spacing: 4 + preferences.interfaceScale.extraTextSpacing) {
                                Text(style.title).font(.body.weight(.semibold)).foregroundStyle(.primary)
                                Text(style.detail).elsepinSupportingText()
                            }.fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            if preferences.visualStyle == style { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(ElsepinTheme.accent) }
                        }.multilineTextAlignment(.leading).padding(.vertical, 4)
                        .frame(minHeight: 56).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(style.title + ", " + style.detail)
                    .accessibilityAddTraits(preferences.visualStyle == style ? [.isSelected] : [])
                }
            } header: { Text("Themes") }.elsepinSettingsRows()
            Section {
                Picker("Surfaces", selection: $preferences.appearanceOverrides.material) {
                    Text("Solid").tag(AppearanceMaterial.solid)
                    Text("Liquid Glass").tag(AppearanceMaterial.glass)
                }
                .accessibilityIdentifier("appearance.surfacePicker")
                .pickerStyle(.menu)
                SurfacePreview(style: preferences.visualStyle)
                if preferences.glassPanel && (reduceTransparency || contrast == .increased) {
                    Text("Using solid surfaces with your current accessibility settings.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                NavigationLink {
                    AppIconSettingsView()
                } label: {
                    HStack(spacing: 12) {
                        if !typeSize.isAccessibilitySize { ElsepinAppIconPreview(selection: preferences.iconSelection, size: 40) }
                        VStack(alignment: .leading, spacing: 4 + preferences.interfaceScale.extraTextSpacing) {
                            Text("Choose App Icon").foregroundStyle(.primary)
                            Text(preferences.iconSelection.title).elsepinSupportingText()
                        }.fixedSize(horizontal: false, vertical: true)
                    }.padding(.vertical, 5)
                }
            } header: { Text("Surfaces & icon") } footer: {
                Text("Surfaces change floating map controls, trays and place actions. The map scale uses Solid in Low Power Mode.")
            }.elsepinSettingsRows()
            Section {
                HStack {
                    Text("Size")
                    Spacer()
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: preferences.mapPinSize)).foregroundStyle(ElsepinTheme.accent)
                        .frame(width: 72, height: 72)
                        .accessibilityHidden(true)
                }
                Slider(value: $preferences.mapPinSize, in: MapPinSize.range, step: 1,
                    label: { Text("Map pin size") },
                    minimumValueLabel: { Text("Small").font(.caption) },
                    maximumValueLabel: { Text("Large").font(.caption) })
                    .accessibilityValue("\(Int(preferences.mapPinSize)) points")
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Maximum map width", value: SavedPinVisibility.label(miles: preferences.mapPinVisibilityMiles))
                    Slider(value: $preferences.mapPinVisibilityMiles, in: SavedPinVisibility.rangeMiles, step: 0.5,
                        label: { Text("Pin visibility range") },
                        minimumValueLabel: { Text("Closer").font(.caption) },
                        maximumValueLabel: { Text("Farther").font(.caption) })
                        .accessibilityValue(SavedPinVisibility.label(miles: preferences.mapPinVisibilityMiles))
                }
            } header: { Text("Map pins") } footer: {
                Text("Saved pins hide when the full map is wider than this range. The scale bar shows the distance of the short line it draws.")
            }.elsepinSettingsRows()

        }
        .elsepinSettingsScreen().loggedNavigationTitle("Appearance").navigationBarTitleDisplayMode(.inline)
    }

    private func sizeStep(_ offset: Int, symbol: String, label: String) -> some View {
        let next = InterfaceScale(rawValue: preferences.interfaceScale.rawValue + offset)
        return Button {
            if let next { preferences.interfaceScale = next }
        } label: {
            Image(systemName: symbol)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(label))
        .disabled(next == nil)
    }

    private var layoutSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                let size = preferences.interfaceScale
                let header = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(spacing: 8))
                header {
                    Text("Interface size")
                    if !typeSize.isAccessibilitySize { Spacer() }
                    Text(size.title).foregroundStyle(.secondary)
                        .accessibilityIdentifier("appearance.scaleTitle")
                }
                HStack(spacing: 4) {
                    sizeStep(-1, symbol: "textformat.size.smaller", label: "Decrease interface size")
                    Slider(value: Binding(
                        get: { Double(preferences.interfaceScale.rawValue) },
                        set: { value in
                            if let scale = InterfaceScale(rawValue: Int(value.rounded())) {
                                preferences.interfaceScale = scale
                            }
                        }
                    ), in: Double(InterfaceScale.ultraCompact.rawValue)...Double(InterfaceScale.largest.rawValue),
                           step: 1, label: { Text("Interface size") })
                        .labelsHidden()
                        .frame(minHeight: 44)
                        .accessibilityValue(size.title)
                        .accessibilityIdentifier("appearance.interfaceScale")
                    sizeStep(1, symbol: "textformat.size.larger", label: "Increase interface size")
                }
            }.padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 4 + preferences.interfaceScale.extraTextSpacing) {
                Text("Riverside Walk").font(.headline)
                    .accessibilityIdentifier("appearance.previewTitle")
                Text("Walking route · 1.2 mi").elsepinSupportingText()
                    .accessibilityIdentifier("appearance.previewDetail")
            }
            .padding(.vertical, preferences.interfaceScale.compactMetric(regular: 6, compact: 6, textSize: typeSize))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Layout preview")
            if preferences.interfaceScale != .standard {
                Button { preferences.interfaceScale = .standard } label: {
                    Label("Reset to Standard", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                    .buttonStyle(ElsepinActionStyle(kind: .secondary, immediatePress: true, compact: true))
                    .accessibilityIdentifier("appearance.resetScale")
            }
        } header: { Text("Text & spacing") } footer: {
            Text(typeSize.isAccessibilitySize
                ? "Your iPhone’s accessibility text size takes priority. You can still adjust spacing."
                : "Smaller sizes leave more space between labels.")
        }.elsepinSettingsRows()
    }
}

private struct SurfacePreview: View {
    let style: ElsepinVisualStyle

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
        Label("Map controls", systemImage: "location.viewfinder")
            .font(.subheadline.weight(.semibold))
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .elsepinGlass(.regular, in: Capsule())
            .padding(12)
            .frame(maxWidth: .infinity)
            .background {
                LinearGradient(colors: [
                    ElsepinPalette.color(.canvas, style: style),
                    ElsepinPalette.color(.accent, style: style).opacity(0.36)
                ], startPoint: .topLeading, endPoint: .bottomTrailing)
                .clipShape(shape)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Map control preview")
            .accessibilityIdentifier("appearance.surfacePreview")
    }
}

private struct StyleSwatch: View {
    let style: ElsepinVisualStyle
    private var dark: Bool { style.defaultAppearance == "dark" }
    private var radius: CGFloat { style.cornerRadius * 0.5 }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Capsule().fill(ElsepinPalette.color(.accent, style: style, dark: dark)).frame(width: 16, height: 4)
            RoundedRectangle(cornerRadius: max(4, radius - 6), style: .continuous)
                .fill(ElsepinPalette.color(.surface, style: style, dark: dark)).frame(height: 12)
        }.padding(6).frame(width: 40, height: 40)
            .background(ElsepinPalette.color(.canvas, style: style, dark: dark), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.primary.opacity(0.14)) }
            .accessibilityHidden(true)
    }
}

struct AppIconSettingsView: View {
    @StateObject private var icons = ElsepinIconController.shared
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        List {
            Section {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(spacing: 16))
                layout {
                    ElsepinAppIconPreview(selection: icons.selected, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(icons.changing ? "Changing icon…" : "Current icon").font(.headline)
                        Text(icons.selected.title).elsepinSupportingText()
                    }.fixedSize(horizontal: false, vertical: true)
                    if icons.changing { ProgressView().accessibilityHidden(true) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
            } footer: { Text("Your Home Screen appearance can tint the icon you choose here.") }.elsepinSettingsRows()
            Section("Alternate designs") {
                LazyVGrid(columns: iconColumns, spacing: 16) {
                    ForEach(ElsepinIconDesign.additions) { design in
                        iconButton(ElsepinIconSelection(design: design), label: design.title)
                    }
                }.padding(.vertical, 4)
            }.elsepinSettingsRows()
            ForEach(ElsepinIconDesign.originals) { design in
                Section(design.title) {
                    LazyVGrid(columns: iconColumns, spacing: 16) {
                        ForEach(design.finishes) { finish in
                            iconButton(ElsepinIconSelection(design: design, finish: finish), label: finish.title)
                        }
                    }.padding(.vertical, 4)
                }.elsepinSettingsRows()
            }
            if !icons.supported {
                Section { Text("This installation doesn’t support changing the Home Screen icon.").font(.subheadline).foregroundStyle(.secondary) }.elsepinSettingsRows()
            }
        }
        .elsepinSettingsScreen().loggedNavigationTitle("App Icon").navigationBarTitleDisplayMode(.inline)
        .onAppear { icons.refresh() }
        .alert("Couldn’t change the app icon", isPresented: Binding(get: { icons.error != nil }, set: { if !$0 { icons.error = nil } })) {
            Button("OK", role: .cancel) { icons.error = nil }
        } message: { Text(icons.error ?? "Try again while Elsepin is open.") }
    }
    private var iconColumns: [GridItem] {
        [GridItem(typeSize.isAccessibilitySize ? .flexible() : .adaptive(minimum: 100), spacing: 12, alignment: .top)]
    }
    private func iconButton(_ choice: ElsepinIconSelection, label: String) -> some View {
        Button { icons.choose(choice) } label: {
            VStack(spacing: 8) {
                ElsepinAppIconPreview(selection: choice)
                    .padding(4)
                    .overlay { RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(choice == icons.selected ? ElsepinTheme.accent : .clear, lineWidth: 2) }
                Text(label).font(.subheadline).foregroundStyle(.primary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                ZStack {
                    if icons.pending == choice {
                        ProgressView().controlSize(.small)
                    } else if choice == icons.selected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(ElsepinTheme.accent)
                    }
                }.frame(height: 20)
                    .accessibilityHidden(true)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: icons.selected)
            }.frame(maxWidth: .infinity).padding(.vertical, 8).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!icons.supported || icons.changing)
        .accessibilityLabel(choice.title)
        .accessibilityValue(icons.pending == choice ? "Changing icon" : choice == icons.selected ? "Selected" : "")
        .accessibilityAddTraits(choice == icons.selected ? [.isSelected] : [])
    }
}
