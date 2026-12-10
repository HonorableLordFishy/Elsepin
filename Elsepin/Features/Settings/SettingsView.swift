import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.interfaceScale) private var scale
    var isRoot = false
    var onWelcomeFinished: ((WelcomeGoal?) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var preferences: SessionPreferences
    @EnvironmentObject private var updates: AppUpdateController
    @Environment(\.scenePhase) private var scenePhase
    @State private var search = ""
    @State private var showsWelcomeGuide = false
    @State private var welcomeDestination: WelcomeGoal?
    @State private var selectedShortcut: SettingsDestination?
    @ObservedObject private var demo = DevModeController.shared

    var body: some View {
        NavigationStack {
            List {
                if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    if let release = updates.notice {
                        Section { AppUpdateNotice(release: release) { updates.dismiss(release) } }
                            .elsepinSettingsRows()
                    }
                    settingsIdentity
                    Section {
                        let layout = typeSize >= .xxxLarge
                            ? AnyLayout(VStackLayout(spacing: 8))
                            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
                        layout {
                            shortcut(.minimizeMap, value: preferences.mapInterface.isMinimized ? "On" : "Off")
                            if typeSize < .xxxLarge {
                                Divider().padding(.vertical, 12).accessibilityHidden(true)
                            }
                            shortcut(.speeds, value: preferences.speedUnit.symbol)
                        }
                        .listRowInsets(EdgeInsets())
                        setting(.shortcuts)
                        setting(.recovery)
                    } header: {
                        directoryHeading("Map & movement")
                    }.elsepinSettingsRows()
                    directorySection("Widgets & alerts") {
                        setting(.widgets)
                        setting(.activity)
                        setting(.notifications)
                    }
                    directorySection("Data & privacy") {
                        setting(.privacy)
                        setting(.backup)
                    }
                    directorySection("Device connections") {
                        NavigationLink { ConnectionSettingsView() } label: { SettingsConnectionSummary() }
                            .accessibilityIdentifier("settings.connection")
                        #if ELSEPIN_TUNNEL_SIGNING_CHECK
                        developmentVPNLink
                        #endif
                        setting(.remoteFindMy)
                    }
                    directorySection("Troubleshooting") {
                        setting(.report)
                        setting(.diagnostics)
                        if demo.enabled {
                            NavigationLink { ExperimentalFeaturesView() } label: {
                                Label("Dev Mode · Demo data", systemImage: "hammer")
                            }
                        }
                        setting(.experimental)
                    }
                    directorySection("App information") {
                        setting(.welcomeGuide)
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
            .navigationDestination(item: $selectedShortcut) { destination(for: $0) }
            .fullScreenCover(isPresented: $showsWelcomeGuide, onDismiss: {
                guard let goal = welcomeDestination else { return }
                welcomeDestination = nil
                onWelcomeFinished?(goal)
            }) {
                destination(for: .welcomeGuide)
            }
            .navigationBarTitleDisplayMode(isRoot ? .large : .inline)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Find a setting")
            .contentMargins(.top, 8, for: .scrollContent)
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
            directoryHeading(title)
        }
        .elsepinSettingsRows()
    }

    private func directoryHeading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.headline.weight(.semibold))
            .foregroundStyle(.primary)
            .textCase(nil)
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
            Button { selectedShortcut = .appearance } label: {
                HStack(spacing: 15) {
                    if !typeSize.isAccessibilitySize {
                        SettingsThemeSample(style: preferences.visualStyle, icon: preferences.iconSelection)
                    }
                    VStack(alignment: .leading, spacing: 5 + scale.extraTextSpacing) {
                        Text("Appearance").elsepinTitle(.title2).foregroundStyle(.primary)
                        Text(preferences.visualStyle.title + " · " + preferences.iconSelection.title)
                            .elsepinSupportingText()
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .padding(16)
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

    private func shortcut(_ item: SettingsDestination, value: String) -> some View {
        Button { selectedShortcut = item } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: item.symbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ElsepinTheme.accent)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3 + scale.extraTextSpacing) {
                    Text(item.title).font(.headline).foregroundStyle(.primary)
                    Text(value).elsepinSupportingText()
                }.fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(ElsepinActionStyle(kind: .row))
        .accessibilityLabel(item.title)
        .accessibilityValue(value)
        .accessibilityIdentifier(item == .minimizeMap ? "settings.minimize" : "settings.speeds")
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
        if item == .welcomeGuide {
            Button { showsWelcomeGuide = true } label: {
                HStack(spacing: 14) {
                    SettingsDirectoryIcon(symbol: item.symbol)
                    Text(item.title).foregroundStyle(.primary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }.frame(minHeight: 44)
            }
            .buttonStyle(ElsepinActionStyle(kind: .row))
            .accessibilityIdentifier("settings.welcomeGuide")
        } else {
            destinationLink(item)
        }
    }

    @ViewBuilder private func destinationLink(_ item: SettingsDestination) -> some View {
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
        case .welcomeGuide:
            FirstRunView { goal in
                welcomeDestination = goal ?? .explore
                showsWelcomeGuide = false
            }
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

/// The active icon sits on two print swatches from the selected theme.
private struct SettingsThemeSample: View {
    let style: ElsepinVisualStyle
    let icon: ElsepinIconSelection

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        ZStack {
            shape.fill(ElsepinPalette.color(.secondary, style: style).opacity(0.40))
                .rotationEffect(.degrees(-15))
                .offset(x: -8, y: 1)
            shape.fill(ElsepinPalette.color(.accent, style: style))
                .rotationEffect(.degrees(-7))
                .offset(x: -3)
            ElsepinAppIconPreview(selection: icon, size: 54)
                .offset(x: 3, y: -1)
        }
        .frame(width: 54, height: 54)
        .padding(.leading, 10).padding(.vertical, 5)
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
    @Environment(\.elsepinVisualStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                .onChange(of: category) { _, _ in search = "" }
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
        if category == .favorites && favoriteCount == 0 && search.isEmpty {
            content
        } else {
            content.searchable(text: $search, prompt: "Search \(category.rawValue.lowercased())")
        }
    }

    private var favoriteCount: Int {
        session.favorites.count + library.trips.lazy.filter(\.isFavorite).count
    }

    private func itemCount(_ category: Category) -> Int? {
        switch category {
        case .favorites: library.isReady ? favoriteCount : nil
        case .pins: session.savedPins.count
        case .routes: library.isReady ? library.trips.count : nil
        case .areas: session.namedAreas.count
        }
    }

    private var content: some View {
        let visibleFolders = category == .areas ? [] : folders
        let pins = category == .favorites || category == .pins ? shownPins : []
        let showsEmptyFavorites = category == .favorites && favoriteCount == 0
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
            if showsEmptyFavorites {
                Section {
                    emptyFavorites
                }
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .elsepinSettingsRows()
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
                        Text(!search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No pins match this search."
                             : category == .favorites ? "Star a pin to find it here."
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
            if !showsEmptyFavorites && (category == .favorites || category == .routes) {
                SavedTripsSection(onChoose: onTrip, favoritesOnly: category == .favorites,
                                  search: search,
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
    private var emptyFavorites: some View {
        let hasSavedItems = !session.savedPins.isEmpty || !library.trips.isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            LibraryMapSample()
                .frame(height: 82)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(hasSavedItems ? "Star your favorites" : "Save your first place")
                        .elsepinTitle(.title2, fallbackWeight: .semibold)
                        .accessibilityAddTraits(.isHeader)
                    Text(hasSavedItems
                         ? "Star a saved pin or route to find it here."
                         : "Find a spot on the map and save it for your next visit.")
                        .elsepinSupportingText(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if hasSavedItems {
                    if !session.savedPins.isEmpty {
                        Button("Browse pins", systemImage: "mappin") { category = .pins }
                            .buttonStyle(ElsepinActionStyle(immediatePress: true))
                    } else {
                        Button("Browse routes", systemImage: Category.routes.symbol) { category = .routes }
                            .buttonStyle(ElsepinActionStyle(immediatePress: true))
                    }
                } else {
                    VStack(spacing: 4) { firstActions }
                }
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var firstActions: some View {
        Button {
            if let onFindPlace {
                onFindPlace()
            } else {
                pinEditor = PinDraft(place: nil, center: session.pin ?? session.simulated ?? session.realCoordinate)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: onFindPlace == nil ? "plus" : "magnifyingglass")
                    .accessibilityHidden(true)
                Text(onFindPlace == nil ? "Add pin" : "Find a place")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(ElsepinActionStyle(immediatePress: true))
        .accessibilityIdentifier(onFindPlace == nil ? "library.addFirstPin" : "library.findFirstPlace")
        if let onCreateRoute {
            Button(action: onCreateRoute) {
                Text("Create a route")
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("library.createFirstRoute")
        }
    }

    @ViewBuilder private var categoryNavigation: some View {
        if typeSize.isAccessibilitySize {
            categoryMenu
        } else {
            Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow { categoryCell(.favorites); categoryCell(.pins) }
                Divider().gridCellColumns(2)
                GridRow { categoryCell(.routes); categoryCell(.areas) }
            }
            .padding(.horizontal, 2)
            .background(ElsepinPalette.color(.surface, style: style),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func categoryCell(_ item: Category) -> some View {
        let isSelected = item == category
        let count = itemCount(item)
        return Button {
            category = item
        } label: {
            HStack(spacing: 8) {
                Image(systemName: item.symbol)
                    .symbolVariant(isSelected ? .fill : .none)
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 25, height: 25)
                    .foregroundStyle(isSelected ? ElsepinTheme.onAccent : ElsepinTheme.accent)
                    .background(isSelected ? ElsepinTheme.accent : Color.clear, in: Circle())
                Text(item.rawValue)
                    .font(.subheadline.weight(isSelected ? .bold : .medium))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let count {
                    Text(count, format: .number)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .contentTransition(reduceMotion ? .identity : .numericText(value: Double(count)))
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: count)
                }
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(ElsepinActionStyle(kind: .row))
        .overlay(alignment: .trailing) {
            if item == .favorites || item == .routes {
                Rectangle()
                    .fill(Color(uiColor: .separator))
                    .frame(width: 0.5)
                    .padding(.vertical, 9)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityLabel(item.rawValue)
        .accessibilityValue(count.map { $0 == 1 ? "1 item" : "\($0) items" } ?? "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(item.identifier)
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
        let query = SavedNameSearch.Query(search)
        let candidates = category == .favorites ? session.favorites : session.savedPins
        return candidates.filter {
            (category == .favorites || selectedFolder == nil || $0.folder == selectedFolder)
                && query.matches(fields: [$0.displayName, $0.folder ?? ""])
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

/// A static street-map vignette for the empty library.
private struct LibraryMapSample: View {
    @Environment(\.elsepinVisualStyle) private var style

    var body: some View {
        let paper = ElsepinPalette.color(.surface, style: style)
        let ink = ElsepinPalette.color(.accent, style: style)
        let water = ElsepinPalette.color(.secondary, style: style)
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            context.fill(Path(bounds), with: .color(paper))
            context.fill(Path(bounds), with: .color(ink.opacity(0.15)))

            // Center-crop the map at a uniform scale so blocks keep their proportions.
            let mapScale = max(size.width / 360, size.height / 88)
            context.translateBy(x: (size.width - 360 * mapScale) / 2, y: (size.height - 88 * mapScale) / 2)
            context.scaleBy(x: mapScale, y: mapScale)

            var streets = context
            streets.rotate(by: .degrees(-17))
            var grid = Path()
            for x in stride(from: -44, through: 440, by: 31) {
                grid.move(to: CGPoint(x: x, y: -80))
                grid.addLine(to: CGPoint(x: x, y: 240))
            }
            for y in stride(from: -80, through: 240, by: 24) {
                grid.move(to: CGPoint(x: -74, y: y))
                grid.addLine(to: CGPoint(x: 440, y: y))
            }
            streets.stroke(grid, with: .color(paper), lineWidth: 4)

            var river = Path()
            river.move(to: CGPoint(x: -8, y: 43))
            river.addCurve(to: CGPoint(x: 109, y: 79), control1: CGPoint(x: 57, y: 26), control2: CGPoint(x: 72, y: 48))
            river.addCurve(to: CGPoint(x: 217, y: 107), control1: CGPoint(x: 144, y: 108), control2: CGPoint(x: 168, y: 111))
            context.stroke(river, with: .color(paper), lineWidth: 22)
            context.stroke(river, with: .color(water.opacity(0.75)), lineWidth: 16)

            var stamp = context.resolve(Image(systemName: "mappin.circle.fill"))
            let marker = CGRect(x: 193, y: 12, width: 38, height: 38)
            context.fill(Path(ellipseIn: marker.insetBy(dx: 3, dy: 3)), with: .color(paper))
            stamp.shading = .color(ink)
            context.draw(stamp, in: marker)
        }
    }
}
