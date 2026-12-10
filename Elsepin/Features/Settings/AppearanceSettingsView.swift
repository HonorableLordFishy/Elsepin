import SwiftUI

struct AppearanceSettingsView: View {
    @EnvironmentObject private var preferences: SessionPreferences
    @Environment(\.dynamicTypeSize) private var typeSize
    private var style: ElsepinVisualStyle { preferences.visualStyle }

    var body: some View {
        List {
            layoutSection
            themeSection
            Section {
                NavigationLink {
                    AppIconSettingsView()
                } label: {
                    HStack(spacing: 12) {
                        if !typeSize.isAccessibilitySize {
                            ElsepinAppIconPreview(selection: preferences.iconSelection, size: 40)
                        }
                        VStack(alignment: .leading, spacing: 4 + preferences.interfaceScale.extraTextSpacing) {
                            Text("Choose App Icon").font(.body.weight(.semibold)).foregroundStyle(.primary)
                            Text(preferences.iconSelection.title).elsepinSupportingText()
                        }.fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 5)
                    .frame(minHeight: 48)
                }
            } header: { Text("App icon") }.elsepinSettingsRows()
            mapPinsSection
        }
        .elsepinSettingsScreen().loggedNavigationTitle("Appearance").navigationBarTitleDisplayMode(.inline)
    }

    private var themeSection: some View {
        Section {
            let column = GridItem(.adaptive(minimum: typeSize >= .xxxLarge ? 260 : 132), spacing: 10)
            LazyVGrid(columns: typeSize.isAccessibilitySize ? [GridItem(.flexible())] : [column], spacing: 10) {
                ForEach(ElsepinVisualStyle.allCases) { choice in
                    themeButton(choice)
                }
            }
            .padding(.vertical, 4)
        } header: { Text("Themes") }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func themeButton(_ choice: ElsepinVisualStyle) -> some View {
        let selected = choice == style
        let accent = ElsepinPalette.color(.accent, style: choice)
        let shape = RoundedRectangle(cornerRadius: choice.cornerRadius, style: .continuous)
        return Button { preferences.visualStyle = choice } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    StyleSwatch(style: choice)
                    Spacer(minLength: 4)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(selected ? accent : Color.secondary.opacity(0.6))
                }
                .accessibilityHidden(true)
                Text(choice.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ElsepinPalette.color(.text, style: choice))
                Text(choice.detail)
                    .font(.footnote)
                    .foregroundStyle(ElsepinPalette.color(.muted, style: choice))
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 96, maxHeight: .infinity, alignment: .topLeading)
            .background(ElsepinPalette.color(.surface, style: choice), in: shape)
            .overlay { shape.strokeBorder(accent.opacity(selected ? 1 : 0.18), lineWidth: selected ? 2 : 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(ElsepinActionStyle(kind: .row))
        .accessibilityLabel(choice.title + ", " + choice.detail)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var mapPinsSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Pin size").font(.body.weight(.semibold))
                        Text("\(Int(preferences.mapPinSize)) points").elsepinSupportingText()
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: preferences.mapPinSize))
                        .foregroundStyle(ElsepinTheme.accent)
                        .frame(width: 64, height: 64)
                        .background(ElsepinTheme.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
                        .accessibilityHidden(true)
                }
                Slider(value: $preferences.mapPinSize, in: MapPinSize.range, step: 1,
                    label: { Text("Map pin size") },
                    minimumValueLabel: { Text("Small").font(.caption) },
                    maximumValueLabel: { Text("Large").font(.caption) })
                    .frame(minHeight: 44)
                    .accessibilityValue("\(Int(preferences.mapPinSize)) points")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Maximum map width").font(.body.weight(.semibold))
                Text(SavedPinVisibility.label(miles: preferences.mapPinVisibilityMiles)).elsepinSupportingText()
                Slider(value: $preferences.mapPinVisibilityMiles, in: SavedPinVisibility.rangeMiles, step: 0.5,
                    label: { Text("Pin visibility range") },
                    minimumValueLabel: { Text("Closer").font(.caption) },
                    maximumValueLabel: { Text("Farther").font(.caption) })
                    .frame(minHeight: 44)
                    .accessibilityValue(SavedPinVisibility.label(miles: preferences.mapPinVisibilityMiles))
            }
            .padding(.vertical, 4)
        } header: { Text("Map pins") } footer: {
            Text("Saved pins hide when the full map is wider than this range. The scale bar shows the distance of the short line it draws.")
        }.elsepinSettingsRows()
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
            layoutPreview
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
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

    private var layoutPreview: some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius)
        return VStack(alignment: .leading, spacing: 0) {
            ElsepinLensStage {
                AppearanceRouteArtwork(accent: ElsepinPalette.color(.accent, style: style))
                    .background(ElsepinPalette.color(.canvas, style: style))
                    .accessibilityHidden(true)
            } control: {
                Text(style.title)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .frame(minHeight: 52)
            }
            .frame(height: typeSize.isAccessibilitySize ? 150 : 118)
            VStack(alignment: .leading, spacing: 4 + preferences.interfaceScale.extraTextSpacing) {
                Text("Riverside Walk").font(.headline)
                    .accessibilityIdentifier("appearance.previewTitle")
                Text("Walking route · 1.2 mi").elsepinSupportingText()
                    .accessibilityIdentifier("appearance.previewDetail")
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, preferences.interfaceScale.compactMetric(regular: 12, compact: 8, textSize: typeSize))
            .background(ElsepinPalette.color(.surface, style: style))
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(ElsepinPalette.color(.accent, style: style).opacity(0.22)) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Layout preview")
    }
}

private struct AppearanceRouteArtwork: View {
    var accent: Color

    var body: some View {
        Canvas { context, size in
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: size.width * x, y: size.height * y)
            }

            for row in 0..<4 {
                let y = CGFloat(row) / 4
                var road = Path()
                road.move(to: point(0, y + 0.16))
                road.addQuadCurve(to: point(1, y - 0.08), control: point(0.48, y + 0.38))
                context.stroke(road, with: .color(accent.opacity(0.18)), lineWidth: 1)
            }
            for column in 0..<6 {
                let x = CGFloat(column) / 5
                var road = Path()
                road.move(to: point(x - 0.09, 0))
                road.addLine(to: point(x + 0.17, 1))
                context.stroke(road, with: .color(accent.opacity(0.14)), lineWidth: 1)
            }

            let start = point(0.12, 0.43)
            let end = point(0.87, 0.73)
            var route = Path()
            route.move(to: start)
            route.addCurve(to: point(0.49, 0.59), control1: point(0.27, 0.15), control2: point(0.38, 0.85))
            route.addQuadCurve(to: end, control: point(0.64, 0.22))
            context.stroke(route, with: .color(accent.opacity(0.16)), style: StrokeStyle(lineWidth: 13, lineCap: .round))
            context.stroke(route, with: .color(accent), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            for center in [start, end] {
                let dot = CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: dot), with: .color(accent))
            }
        }
    }
}

private struct StyleSwatch: View {
    let style: ElsepinVisualStyle

    var body: some View {
        HStack(spacing: 4) {
            ForEach([ElsepinVisualStyle.Ink.canvas, .secondary, .accent], id: \.self) { ink in
                Circle().fill(ElsepinPalette.color(ink, style: style))
                    .overlay { Circle().strokeBorder(ElsepinPalette.color(.text, style: style).opacity(0.18)) }
                    .frame(width: 15, height: 15)
            }
        }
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
