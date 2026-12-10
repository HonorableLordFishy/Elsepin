import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.interfaceScale) private var scale
    var isRoot = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var preferences: SessionPreferences
    @EnvironmentObject private var updates: AppUpdateController
    @Environment(\.scenePhase) private var scenePhase
    @State private var search = ""
    @State private var showAppearance = false
    @ObservedObject private var demo = DevModeController.shared

    var body: some View {
        NavigationStack {
            List {
                if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    if let release = updates.notice {
                        Section { AppUpdateNotice(release: release) { updates.dismiss(release) } }
                            .elsepinSettingsRows()
                    }
                    if demo.enabled {
                        Section {
                            NavigationLink { ExperimentalFeaturesView() } label: {
                                Label("Dev Mode · Demo data", systemImage: "hammer")
                            }
                        }.elsepinSettingsRows()
                    }
                    settingsIdentity
                    directorySection("Connections") {
                        NavigationLink { ConnectionSettingsView() } label: { SettingsConnectionSummary() }
                            .accessibilityIdentifier("settings.connection")
                        #if ELSEPIN_TUNNEL_SIGNING_CHECK
                        developmentVPNLink
                        #endif
                        setting(.remoteFindMy)
                    }
                    directorySection("Map & movement") {
                        setting(.minimizeMap)
                        setting(.shortcuts)
                        setting(.speeds)
                        setting(.recovery)
                    }
                    directorySection("Widgets & alerts") {
                        setting(.widgets)
                        setting(.activity)
                        setting(.notifications)
                    }
                    directorySection("Data & privacy") {
                        setting(.privacy)
                        setting(.backup)
                    }
                    directorySection("Troubleshooting") {
                        setting(.report)
                        setting(.diagnostics)
                        setting(.experimental)
                    }
                    directorySection("App information") {
                        setting(.updates)
                        setting(.about)
                    }
                } else {
                    let matches = SettingsDestination.results(for: search)
                    #if ELSEPIN_TUNNEL_SIGNING_CHECK
                    let vpnMatches = "Development VPN (Experimental) LocalDevVPN tunnel".localizedCaseInsensitiveContains(
                        search.trimmingCharacters(in: .whitespacesAndNewlines))
                    #else
                    let vpnMatches = false
                    #endif
                    if matches.isEmpty && !vpnMatches { ContentUnavailableView.search(text: search).listRowBackground(Color.clear) }
                    else {
                        directorySection("Results") {
                            #if ELSEPIN_TUNNEL_SIGNING_CHECK
                            if vpnMatches { developmentVPNLink }
                            #endif
                            ForEach(matches) { setting($0) }
                        }
                    }
                }
            }
            .elsepinSettingsScreen().loggedNavigationTitle("Settings")
            .navigationDestination(isPresented: $showAppearance) { AppearanceSettingsView() }
            // Keep the title compact, while the native drawer still reveals search
            // on scroll. Reserve content spacing instead of overlaying a search bar.
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Find a setting")
            .contentMargins(.top, 16, for: .scrollContent)
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                await updates.checkIfDue()
            }
            .toolbar {
                if !isRoot { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
        }
    }

    private func directorySection<Rows: View>(_ title: LocalizedStringKey,
                                              @ViewBuilder rows: () -> Rows) -> some View {
        Section {
            rows()
        } header: {
            Text(title).font(.headline.weight(.semibold))
                .foregroundStyle(.primary).textCase(nil)
        }
        .elsepinSettingsRows()
    }

    #if ELSEPIN_TUNNEL_SIGNING_CHECK
    private var developmentVPNLink: some View {
        NavigationLink { DevelopmentTunnelSettingsView() } label: {
            HStack(spacing: 12) {
                SettingsDirectoryIcon(symbol: "lock.shield")
                Text("Development VPN (Experimental)").foregroundStyle(.primary)
            }.frame(minHeight: 44)
        }.accessibilityIdentifier("settings.vpn")
    }
    #endif

    private var settingsIdentity: some View {
        Section {
            Button { showAppearance = true } label: {
                VStack(alignment: .leading, spacing: 0) {
                    ElsepinLensStage {
                        SettingsThemeMap(style: preferences.visualStyle)
                    } control: {
                        Label("Customize", systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .frame(minHeight: 52)
                    }
                    .frame(height: typeSize.isAccessibilitySize ? 78 : 96)
                    .accessibilityHidden(true)

                    HStack(alignment: .center, spacing: 14) {
                        ElsepinAppIconPreview(selection: preferences.iconSelection,
                                              size: typeSize.isAccessibilitySize ? 44 : 58)
                        VStack(alignment: .leading, spacing: 3 + scale.extraTextSpacing) {
                            Text("Appearance").elsepinTitle(.title2).foregroundStyle(.primary)
                            Text("\(preferences.visualStyle.title) · \(preferences.iconSelection.title)")
                                .elsepinSupportingText()
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(ElsepinActionStyle(kind: .row))
            .accessibilityLabel("Appearance")
            .accessibilityValue("\(preferences.visualStyle.title) theme, \(preferences.iconSelection.title) icon")
            .accessibilityIdentifier("settings.appearance")
            .listRowInsets(EdgeInsets())
        }.elsepinSettingsRows()
    }

    private func currentValue(for item: SettingsDestination) -> String? {
        switch item {
        case .appearance: return preferences.visualStyle.title
        case .minimizeMap: return preferences.mapInterface.isMinimized ? "On" : "Off"
        case .activity: return preferences.liveActivities ? "On" : "Off"
        case .speeds: return preferences.speedUnit.symbol
        case .updates: return updates.availableUpdate == nil ? nil : "New"
        default: return nil
        }
    }

    @ViewBuilder private func setting(_ item: SettingsDestination) -> some View {
        let value = currentValue(for: item)
        let link = NavigationLink { destination(for: item) } label: {
            HStack(spacing: 14) {
                SettingsDirectoryIcon(symbol: item.symbol)
                VStack(alignment: .leading, spacing: 4 + scale.extraTextSpacing) {
                    Text(item.title).foregroundStyle(.primary)
                    if item == .report {
                        Text("Automatic details omit locations").elsepinSupportingText()
                    } else if item == .diagnostics {
                        Text("Developer logs include exact locations").elsepinSupportingText()
                    }
                    if typeSize.isAccessibilitySize, let value {
                        Text(value).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 4)
                Spacer(minLength: 4)
                if !typeSize.isAccessibilitySize, let value {
                    Text(value).font(.subheadline).foregroundStyle(.secondary)
                }
            }.frame(minHeight: 44)
        }
        if let value {
            let valued = link.accessibilityLabel(item.title).accessibilityValue(value)
            if item == .minimizeMap { valued.accessibilityIdentifier("settings.minimize") }
            else { valued }
        } else {
            link
        }
    }

    @ViewBuilder private func destination(for item: SettingsDestination) -> some View {
        switch item {
        case .minimizeMap: MapInterfaceSettingsView()
        case .updates:
            List { AppUpdateStatusSection() }.elsepinSettingsScreen().loggedNavigationTitle("Software updates").navigationBarTitleDisplayMode(.inline)
        case .connection: ConnectionSettingsView()
        case .appearance: AppearanceSettingsView()
        case .activity, .notifications:
            List { SessionSettingsSections(category: item == .activity ? .activity : .warnings) }
                .elsepinSettingsScreen().loggedNavigationTitle(item.title).navigationBarTitleDisplayMode(.inline)
        case .privacy: PrivacySettingsView()
        case .speeds: UsualSpeedsSettingsView()
        case .shortcuts: PanelShortcutsView()
        case .widgets: HomeWidgetsSettingsView()
        case .recovery: TripRecoveryView()
        case .experimental: ExperimentalFeaturesView()
        case .remoteFindMy: FindMyChecksView()
        case .report: ProblemReportView()
        case .diagnostics:
            List { DeveloperLogExportSection() }.elsepinSettingsScreen()
                .loggedNavigationTitle("Diagnostics").navigationBarTitleDisplayMode(.inline)
        case .about: ElsepinAboutSettingsView()
        case .backup: LibraryBackupView()
        }
    }

}

private struct SettingsDirectoryIcon: View {
    @Environment(\.elsepinVisualStyle) private var style
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.body.weight(.medium))
            .foregroundStyle(ElsepinPalette.color(.secondary, style: style))
            .frame(width: 28)
            .accessibilityHidden(true)
    }
}

/// A printed route sample shows the selected theme's inks underneath the glass control.
private struct SettingsThemeMap: View {
    let style: ElsepinVisualStyle

    var body: some View {
        Canvas { context, size in
            let paper = ElsepinPalette.color(.canvas, style: style)
            let ink = ElsepinPalette.color(.secondary, style: style)
            let routeColor = ElsepinPalette.color(.accent, style: style)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))
            let layout = CGAffineTransform(scaleX: size.width / 340, y: size.height / 96)

            var contours = Path()
            for band in -5...15 {
                let y = CGFloat(band * 9)
                contours.move(to: CGPoint(x: -10, y: y + 3))
                contours.addCurve(to: CGPoint(x: 164, y: y - 28),
                                  control1: CGPoint(x: 53, y: y + 10), control2: CGPoint(x: 108, y: y - 44))
                contours.addCurve(to: CGPoint(x: 352, y: y + 22),
                                  control1: CGPoint(x: 252, y: y - 4), control2: CGPoint(x: 254, y: y + 39))
            }
            context.stroke(contours.applying(layout), with: .color(ink.opacity(0.30)), lineWidth: 1)

            var route = Path()
            let start = CGPoint(x: 44, y: 67)
            let waypoint = CGPoint(x: 143, y: 29)
            route.move(to: start)
            route.addLine(to: CGPoint(x: 72, y: 67))
            route.addLine(to: CGPoint(x: 107, y: 29))
            route.addLine(to: waypoint)
            route.addLine(to: CGPoint(x: 178, y: 64))
            route.addLine(to: CGPoint(x: 277, y: 64))
            route.addLine(to: CGPoint(x: 317, y: 24))
            route.addLine(to: CGPoint(x: 348, y: 24))
            let routeOnMap = route.applying(layout)
            context.stroke(routeOnMap, with: .color(paper), style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
            context.stroke(routeOnMap, with: .color(routeColor), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            for point in [start.applying(layout), waypoint.applying(layout)] {
                let marker = Path(ellipseIn: CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8))
                context.fill(marker, with: .color(paper))
                context.stroke(marker, with: .color(routeColor), lineWidth: 2)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct SettingsConnectionSummary: View {
    @Environment(\.interfaceScale) private var scale
    @EnvironmentObject private var session: SpoofSession
    var body: some View {
        ForegroundTimeline { _ in
            HStack(spacing: 14) {
                SettingsDirectoryIcon(symbol: SettingsDestination.connection.symbol)
                VStack(alignment: .leading, spacing: 4 + scale.extraTextSpacing) {
                    Text("Connection").font(.body).foregroundStyle(.primary)
                    Text(session.effectivePhase.title).font(.subheadline).foregroundStyle(session.effectivePhase.color)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
    }
}

/// Details stay available without filling the screen before someone needs them.
struct SettingsHelp: View {
    var title = "How it works"
    let lines: [String]
    var body: some View {
        DisclosureGroup {
            ForEach(lines.indices, id: \.self) { index in
                Text(lines[index]).font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 3)
            }
        } label: {
            Label(title, systemImage: "questionmark.circle")
                .font(.subheadline).foregroundStyle(.secondary)
                .padding(.vertical, 3)
        }
    }
}

struct ConnectionSettingsView: View {
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    @State private var showImporter = false
    @State private var showPairOnDevice = false
    @State private var confirmRemovePairing = false
    @State private var showSetupChecklist = false
    private var pairingChangeBlocked: Bool { session.hasSession || session.isBusy }
    private var supportsOnDevicePairing: Bool {
        if #available(iOS 27.0, *) { return true }
        return false
    }
    var body: some View {
        List {
            SessionSettingsSections(category: .connection)
            Section {
                NavigationLink("Development tunnel") { DevelopmentTunnelSettingsView() }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("settings.developmentTunnel")
            }.elsepinSettingsRows()
            Section {
                Button { showSetupChecklist = true } label: { Label("Review setup checklist", systemImage: "checklist").frame(minHeight: 44) }
                    .disabled(session.hasSession || session.isBusy)
                if session.hasSession { Text("Stop spoofing before running a setup check.").font(.footnote).foregroundStyle(.secondary) }
            }.elsepinSettingsRows()
            Section("iPhone pairing") {
                Label(pairing.hasPairingFile ? "Pairing file ready" : "Pairing needed",
                      systemImage: pairing.hasPairingFile ? "checkmark.circle" : "exclamationmark.circle")
                    .foregroundStyle(pairing.hasPairingFile ? ElsepinTheme.statusGood : ElsepinTheme.statusWarn)
                if supportsOnDevicePairing {
                    Button("Pair on this iPhone") { showPairOnDevice = true }.frame(minHeight: 44)
                        .disabled(pairingChangeBlocked)
                }
                DisclosureGroup("Import or manage pairing") {
                    Button("Import pairing file") { showImporter = true }.frame(minHeight: 44)
                    Button("Paste pairing file") {
                        guard canReplacePairing() else { return }
                        do { try pairing.importPairingFromClipboard() }
                        catch { session.lastError = error.localizedDescription }
                    }.frame(minHeight: 44)
                    if pairing.hasPairingFile {
                        Button("Remove pairing file", role: .destructive) { confirmRemovePairing = true }
                            .frame(minHeight: 44)
                    }
                    Text("Use an RPPairing file from idevice_pair. A SideStore pairing file is different.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .disabled(pairingChangeBlocked)
                if session.hasSession { Text("Stop spoofing before changing this iPhone’s pairing.").font(.footnote).foregroundStyle(.secondary) }
                SettingsHelp(title: "Pairing help", lines: [
                    supportsOnDevicePairing
                        ? "Tap Pair on this iPhone, then follow the code shown there. No computer is needed."
                        : "Create an RPPairing file with idevice_pair on a computer, then import it here.",
                    "Choose the pairing file from Files, or paste its contents when file selection is unavailable."
                ])
            }.elsepinSettingsRows()
        }
        .elsepinSettingsScreen().loggedNavigationTitle("Connection").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showImporter) {
            PairingDocumentPicker(onPick: { url in
                showImporter = false
                guard canReplacePairing() else { return }
                do { try pairing.importPairing(from: url) }
                catch { session.lastError = error.localizedDescription }
            }, onCancel: { showImporter = false }).ignoresSafeArea()
        }
        .loggedConfirmationDialog("Remove this iPhone’s pairing?", isPresented: $confirmRemovePairing, titleVisibility: .visible) {
            Button("Remove pairing", role: .destructive) {
                guard canReplacePairing() else { return }
                do { try pairing.removePairing() } catch { session.lastError = error.localizedDescription }
            }
        } message: { Text("You’ll need to pair this iPhone again before sending another location. Saved places and routes stay here.") }
        .sheet(isPresented: $showSetupChecklist) {
            SetupFlowView(initialStep: SetupGate.initialStep(hasPairingFile: pairing.hasPairingFile), isReview: true, onFinished: {
                SetupGate.markComplete(); showSetupChecklist = false
            }, onSkip: { showSetupChecklist = false })
        }
        .sheet(isPresented: $showPairOnDevice) { PairOnDeviceView().environmentObject(pairing) }
        .onChange(of: pairingChangeBlocked) { _, blocked in
            if blocked { showPairOnDevice = false }
        }
    }

    private func canReplacePairing() -> Bool {
        guard !pairingChangeBlocked else {
            session.lastError = "Stop spoofing before changing this iPhone’s pairing."
            return false
        }
        return true
    }
}

struct DevelopmentTunnelSettingsView: View {
    @EnvironmentObject private var session: SpoofSession
    #if ELSEPIN_TUNNEL_SIGNING_CHECK
    @EnvironmentObject private var preferences: SessionPreferences
    #endif
    @Environment(\.scenePhase) private var scenePhase
    @State private var tunnelIP = TunnelConfig.externalIP
    @State private var matchingInterface = LocalDevVPN.hasMatchingInterface
    #if ELSEPIN_TUNNEL_SIGNING_CHECK
    @ObservedObject private var builtIn = DevelopmentTunnelController.shared
    #endif

    var body: some View {
        List {
            #if ELSEPIN_TUNNEL_SIGNING_CHECK
            PairedDeveloperConnectionSection()
            Section {
                Toggle("Show VPN icon on map", isOn: $preferences.showVPNShortcut)
                    .accessibilityIdentifier("developmentTunnel.showMapShortcut")
                NavigationLink("LocalDevVPN settings") {
                    List { externalConnectionSettings }
                        .elsepinSettingsScreen().navigationTitle("LocalDevVPN").navigationBarTitleDisplayMode(.inline)
                }.accessibilityIdentifier("developmentTunnel.externalSettings")
                NavigationLink("VPN startup test") {
                    List {
                        DevelopmentTunnelSigningSection(canStart: {
                            !session.hasSession && session.canChangeTunnelAddress && !matchingInterface
                        }, controller: builtIn)
                    }.elsepinSettingsScreen().navigationTitle("VPN startup test").navigationBarTitleDisplayMode(.inline)
                }.accessibilityIdentifier("developmentTunnel.startupTest")
            }.elsepinSettingsRows()
            #else
            externalConnectionSettings
            #endif
        }
        .elsepinSettingsScreen().loggedNavigationTitle("Development tunnel").navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: refreshInterface)
        .onChange(of: scenePhase) { _, phase in if phase == .active { refreshInterface() } }
    }

    @ViewBuilder private var externalConnectionSettings: some View {
        Section {
            LabeledContent("Provider", value: "LocalDevVPN")
                .accessibilityIdentifier("developmentTunnel.provider")
            LabeledContent("VPN interface", value: matchingInterface ? "Matching address seen" : "No matching address seen")
                .accessibilityIdentifier("developmentTunnel.interface")
            LocalDevVPNControlRow()
                #if ELSEPIN_TUNNEL_SIGNING_CHECK
                .disabled(builtIn.isInUse)
                #endif
        } footer: {
            Text("Open LocalDevVPN, then return to Elsepin.")
        }.elsepinSettingsRows()
        Section {
            DisclosureGroup("Advanced connection settings") {
                Group {
                    TextField("Device tunnel IP", text: $tunnelIP)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .onSubmit(saveTunnelAddress)
                    Button("Save tunnel IP", action: saveTunnelAddress).elsepinRowAction()
                }.disabled(!session.canChangeTunnelAddress)
                if !session.canChangeTunnelAddress {
                    Text("Stop spoofing to change the tunnel IP.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Text("Default is \(TunnelConfig.defaultIP). Change this only if LocalDevVPN uses a different address.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }.elsepinSettingsRows()
    }

    private func refreshInterface() {
        matchingInterface = LocalDevVPN.hasMatchingInterface
    }

    private func saveTunnelAddress() {
        guard session.canChangeTunnelAddress else { return }
        TunnelConfig.setTargetIP(tunnelIP)
        tunnelIP = TunnelConfig.externalIP
        refreshInterface()
    }
}

struct LocalDevVPNControlRow: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var installed = LocalDevVPN.isInstalled

    var body: some View {
        Button(installed ? "Open LocalDevVPN" : "Get LocalDevVPN", action: LocalDevVPN.openOrInstall)
            .elsepinRowAction()
            .accessibilityIdentifier("localDevVPN.openOrInstall")
            .accessibilityHint(installed ? "Opens LocalDevVPN." : "Opens the LocalDevVPN download.")
            .onAppear { installed = LocalDevVPN.isInstalled }
            .onChange(of: scenePhase) { _, phase in if phase == .active { installed = LocalDevVPN.isInstalled } }
    }
}

private struct ElsepinAboutSettingsView: View {
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 48.0
    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? short : "\(short) (\(build))"
    }
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 18) {
                    ElsepinAppMark().foregroundStyle(ElsepinTheme.accent.gradient).frame(width: 72, height: 72).accessibilityHidden(true)
                    Text("Elsepin").font(.system(size: titleSize, weight: .bold)).tracking(-2)
                    ElsepinSignature()
                }.padding(.vertical, 24).frame(maxWidth: .infinity, alignment: .leading)
                    .listRowBackground(Color.clear)
            }.elsepinSettingsRows()
            Section {
                LabeledContent("Version", value: appVersion)
                LabeledContent("Engine", value: "idevice DVT location simulation")
            }.elsepinSettingsRows()
            AppUpdateStatusSection()
            Section("Built on open source") {
                NavigationLink { ElsepinAcknowledgmentsView() } label: { Label("Licenses & acknowledgments", systemImage: "text.document") }
            }.elsepinSettingsRows()
        }.elsepinSettingsScreen().loggedNavigationTitle("About Elsepin").navigationBarTitleDisplayMode(.inline)
    }
}

struct PlacesView: View {
    @Environment(\.interfaceScale) private var scale
    var isRoot = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var library: TripLibrary
    private enum Category: String, CaseIterable {
        case favorites = "Favorites", pins = "Pins", routes = "Routes", areas = "Areas"

        var symbol: String {
            switch self {
            case .favorites: "star"
            case .pins: "mappin"
            case .routes: "point.topleft.down.to.point.bottomright.curvepath"
            case .areas: "square.dashed"
            }
        }

        var identifier: String { "library.category." + rawValue.lowercased() }
    }
    @State private var category = Category.favorites
    @State private var search = ""
    @ObservedObject private var demo = DevModeController.shared
    @State private var selectedFolder: String?
    @State private var pinEditor: PinDraft?
    @State private var areaEditor: NamedAreaDraft?
    @State private var folderPlace: SavedPlace?
    @State private var deletingPlace: SavedPlace?
    var onTrip: (SavedTrip) -> Void = { _ in }
    var onPlace: (SavedPlace) -> Void = { _ in }
    var onFindPlace: (() -> Void)? = nil
    var onCreateRoute: (() -> Void)? = nil

    var body: some View {
        NavigationStack {
            searchableContent
                .listRowSpacing(0)
                .listSectionSpacing(24 + scale.extraTextSpacing)
                .elsepinScreen()
                .loggedNavigationTitle("Library")
                .toolbar { if !isRoot { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } } }
                .fullScreenCover(item: $pinEditor) { draft in PinEditor(draft: draft) }
                .fullScreenCover(item: $areaEditor) { draft in
                    NamedAreaEditor(draft: draft) { area in
                        session.replaceNamedAreas(session.namedAreas.filter { $0.id != area.id } + [area])
                    }
                }
                .sheet(item: $folderPlace) { place in
                    LibraryFolderSheet(current: place.folder, folders: folders) { session.moveFavorite(place, folder: $0) }
                }
                .loggedConfirmationDialog("Delete pin?", isPresented: Binding(get: { deletingPlace != nil }, set: { if !$0 { deletingPlace = nil } }), titleVisibility: .visible) {
                    Button("Delete pin", role: .destructive) {
                        if let deletingPlace { session.removeFavorite(deletingPlace) }
                        deletingPlace = nil
                    }
                    Button("Cancel", role: .cancel) { deletingPlace = nil }
                } message: {
                    Text("\(deletingPlace?.displayName ?? "This pin") will move to Recently Deleted for 30 days.")
                }
        }
    }

    @ViewBuilder private var searchableContent: some View {
        if category == .favorites { content }
        else { content.searchable(text: $search, prompt: "Search \(category.rawValue.lowercased())") }
    }
    private var content: some View {
        let visibleFolders = category == .areas ? [] : folders
        let pins = category == .favorites || category == .pins ? shownPins : []
        let showsFirstPlace = category == .favorites && session.savedPins.isEmpty && library.trips.isEmpty
            && library.isReady && library.error == nil && session.savedPinRecoveryCount == 0
            && session.journey == nil && !session.isBusy
        return List {
            Section {
                categoryNavigation
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            if (category == .pins || (category == .routes && library.isReady)) && !visibleFolders.isEmpty {
                Section {
                    Picker(selection: $selectedFolder) {
                        Text("All saved items").tag(String?.none)
                        ForEach(visibleFolders, id: \.self) { Text($0).tag(Optional($0)) }
                    } label: {
                        Label("Folder", systemImage: "folder")
                    }
                    .frame(minHeight: 44)
                }.elsepinSettingsRows()
            }
            if showsFirstPlace {
                Section {
                    firstPlace
                }.elsepinSettingsRows()
            } else if category == .favorites || category == .pins {
                Section {
                    if session.savedPinRecoveryCount > 0 {
                        NavigationLink { SavedPlaceRecoveryView() } label: {
                            Label("Some saved-place data couldn't be read. Review recovery copies.", systemImage: "exclamationmark.triangle")
                                .font(.subheadline)
                        }
                    }
                    if category == .pins {
                        Button("Add pin", systemImage: "mappin.and.ellipse") {
                            pinEditor = PinDraft(place: nil, center: session.pin ?? session.simulated ?? session.realCoordinate)
                        }.elsepinRowAction()
                    }
                    if pins.isEmpty {
                        Text(category == .favorites ? "Star a pin to find it here."
                             : !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No pins match this search."
                             : selectedFolder != nil ? "No pins in this folder."
                             : "Name pins on the map, or add one here.")
                            .elsepinSupportingText()
                            .padding(.vertical, 4)
                    }
                    ForEach(pins) { place in pinRow(place) }
                } header: {
                    if category == .favorites { Text("Pins") }
                }.elsepinSettingsRows()
            }
            if !showsFirstPlace && (category == .favorites || category == .routes) {
                SavedTripsSection(onChoose: onTrip, favoritesOnly: category == .favorites,
                                  search: category == .favorites ? "" : search,
                                  folder: category == .favorites ? nil : selectedFolder, folders: visibleFolders, onCreate: onCreateRoute)
            }
            if category == .areas {
                NamedAreasSection(search: search) { area in
                    areaEditor = NamedAreaDraft(area: area, center: session.pin ?? session.simulated ?? session.realCoordinate)
                }
            }
            Section {
                NavigationLink { RecentlyDeletedView() } label: { Label("Recently Deleted", systemImage: "trash") }
            }.elsepinSettingsRows()
        }
    }
    private var firstPlace: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "map.fill")
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(ElsepinTheme.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text("Save your first place")
                    .elsepinTitle(.title2, fallbackWeight: .semibold)
                    .accessibilityAddTraits(.isHeader)
                Text("Star a pin or a saved route to keep it here in Favorites.")
                    .elsepinSupportingText(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let onFindPlace {
                Button("Find a place", systemImage: "magnifyingglass", action: onFindPlace)
                    .buttonStyle(ElsepinActionStyle(immediatePress: true))
                    .accessibilityIdentifier("library.findFirstPlace")
            } else {
                Button("Add pin", systemImage: "plus") {
                    pinEditor = PinDraft(place: nil, center: session.pin ?? session.simulated ?? session.realCoordinate)
                }.buttonStyle(ElsepinActionStyle(immediatePress: true))
            }
        }
        .padding(.vertical, 12)
    }
    @ViewBuilder private var categoryNavigation: some View {
        if typeSize.isAccessibilitySize {
            categoryMenu
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    ForEach(Category.allCases, id: \.self) { item in
                        Button {
                            category = item
                        } label: {
                            VStack(spacing: 5) {
                                Image(systemName: item.symbol)
                                    .font(.callout.weight(.semibold))
                                    .accessibilityHidden(true)
                                Text(item.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .padding(.horizontal, 3)
                            .frame(minWidth: 44, maxWidth: .infinity, minHeight: 54)
                            .foregroundStyle(category == item ? ElsepinTheme.onAccent : Color.primary)
                            .background(category == item ? ElsepinTheme.accent : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(ElsepinActionStyle(kind: .row))
                        .accessibilityAddTraits(category == item ? .isSelected : [])
                        .accessibilityIdentifier(item.identifier)
                    }
                }
                .padding(4)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))

                categoryMenu
            }
        }
    }

    private var categoryMenu: some View {
        Menu {
            Picker("Library category", selection: $category) {
                ForEach(Category.allCases, id: \.self) { item in
                    Label(item.rawValue, systemImage: item.symbol).tag(item)
                }
            }
        } label: {
            HStack(spacing: 12) {
                Label(category.rawValue, systemImage: category.symbol)
                    .font(.body.weight(.semibold))
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .padding(10)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(ElsepinActionStyle(kind: .row))
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityLabel("Library category")
        .accessibilityValue(category.rawValue)
        .accessibilityIdentifier("library.category")
    }
    private var folders: [String] { Array(Set(session.savedPins.compactMap(\.folder) + library.trips.compactMap(\.folder))).sorted() }
    private var shownPins: [SavedPlace] {
        if category == .favorites { return session.favorites }
        let query = SavedNameSearch.Query(search)
        return session.savedPins.filter {
            (selectedFolder == nil || $0.folder == selectedFolder) && query.matches(fields: [$0.displayName, $0.folder ?? ""])
        }
    }
    private func pinRow(_ place: SavedPlace) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            Button { onPlace(place); if !isRoot { dismiss() } } label: {
                HStack(spacing: 10) {
                    if !typeSize.isAccessibilitySize {
                        SavedPlaceBadge(symbol: place.symbol, tint: place.tint, emoji: place.emoji)
                    }
                    VStack(alignment: .leading, spacing: 3 + scale.extraTextSpacing) {
                        Text(place.displayName).elsepinTitle(.body, fallbackWeight: .semibold)
                        if let folder = place.folder, selectedFolder == nil || category == .favorites {
                            Text(folder).elsepinSupportingText(.footnote)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 5)
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(ElsepinActionStyle(kind: .row))
            .accessibilityLabel(place.displayName)
            .accessibilityValue(place.folder ?? "")
            .accessibilityHint("Shows this pin on the map.")

            HStack(spacing: 4) {
                Button { session.togglePinFavorite(place) } label: {
                    pinActionIcon(place.isFavorite ? "star.fill" : "star",
                                  color: place.isFavorite ? ElsepinTheme.accent : .secondary)
                }
                .buttonStyle(ElsepinActionStyle(kind: .row))
                .frame(width: 44)
                .accessibilityLabel(place.isFavorite ? "Unfavorite \(place.displayName)" : "Favorite \(place.displayName)")
                Menu {
                    Button("Edit pin", systemImage: "pencil") { pinEditor = PinDraft(place: place, center: place.coordinate) }
                    Button("Move to folder…", systemImage: "folder") { folderPlace = place }
                    Button("Delete pin", role: .destructive) { deletingPlace = place }
                } label: {
                    pinActionIcon("ellipsis", color: .secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Options for \(place.displayName)")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", systemImage: "trash") { deletingPlace = place }.tint(.red)
            Button(place.isFavorite ? "Unfavorite" : "Favorite", systemImage: place.isFavorite ? "star.slash" : "star") {
                session.togglePinFavorite(place)
            }.tint(.orange)
        }
    }

    private func pinActionIcon(_ symbol: String, color: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 34, height: 34)
            .background(Color.primary.opacity(0.06), in: Circle())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

}
