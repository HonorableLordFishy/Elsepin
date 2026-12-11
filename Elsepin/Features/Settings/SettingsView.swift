import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.interfaceScale) private var scale
    var isRoot = false
    var onWelcomeFinished: ((WelcomeGoal) -> Void)? = nil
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
            VStack(alignment: .leading, spacing: 12) {
                SettingsThemeSample(style: preferences.visualStyle, icon: preferences.iconSelection)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                let layout = typeSize >= .xxxLarge
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    Text("Appearance").elsepinTitle(.title2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    Button("Customize") { selectedShortcut = .appearance }
                        .buttonStyle(ElsepinActionStyle(kind: .secondary, immediatePress: true, compact: true))
                        .accessibilityLabel("Customize appearance")
                        .accessibilityValue("\(preferences.visualStyle.title) theme, \(preferences.iconSelection.title) icon")
                        .accessibilityIdentifier("settings.appearance")
                }
            }
            .padding(16)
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
            FirstRunView(onClose: { showsWelcomeGuide = false },
                         colorScheme: preferences.colorScheme, iconSelection: preferences.iconSelection) { goal in
                welcomeDestination = goal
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
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    var body: some View {
        ForegroundTimeline(enabled: session.hasSession) { _ in
            HStack(spacing: 14) {
                SettingsDirectoryIcon(symbol: SettingsDestination.connection.symbol)
                VStack(alignment: .leading, spacing: 4 + scale.extraTextSpacing) {
                    Text("Connection").font(.body).foregroundStyle(.primary)
                    let needsPairing = !pairing.hasPairingFile && !session.hasSession
                    Text(needsPairing ? "Pair your iPhone" : session.statusTitle)
                        .font(.subheadline)
                        .foregroundStyle(needsPairing || session.showsClosedSessionNotice ? Color.secondary : session.effectivePhase.color)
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
    @EnvironmentObject private var preferences: SessionPreferences
    @State private var showSetupChecklist = false

    var body: some View {
        List {
            SessionSettingsSections(category: .connection)
            ConnectionPairingSection()
            Section {
                Button("Review setup checklist", systemImage: "checklist") { showSetupChecklist = true }
                    .frame(minHeight: 44)
                    .disabled(session.hasSession || session.isBusy)
                NavigationLink("Development tunnel") { DevelopmentTunnelSettingsView() }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("settings.developmentTunnel")
            }.elsepinSettingsRows()
            Section("Connection checks") {
                Stepper(value: $preferences.connectionCheckSeconds, in: 3...15) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Check interval")
                        Text("\(preferences.connectionCheckSeconds) seconds").elsepinSupportingText()
                    }
                }.frame(minHeight: 44)
            }.elsepinSettingsRows()
        }
        .elsepinSettingsScreen().loggedNavigationTitle("Connection").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showSetupChecklist) {
            SetupFlowView(initialStep: SetupGate.initialStep(hasPairingFile: pairing.hasPairingFile), isReview: true, onFinished: {
                SetupGate.markComplete(); showSetupChecklist = false
            }, onSkip: { showSetupChecklist = false })
        }
    }
}

struct ConnectionPairingSection: View {
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    @State private var showImporter = false
    @State private var showPairOnDevice = false
    @State private var confirmRemovePairing = false
    @State private var pairingError: String?
    private var pairingChangeBlocked: Bool { session.hasSession || session.isBusy }
    private var supportsOnDevicePairing: Bool {
        if #available(iOS 27.0, *) { return true }
        return false
    }

    var body: some View {
        Section {
            Label(pairing.hasPairingFile ? "Pairing file ready" : "Pairing needed",
                  systemImage: pairing.hasPairingFile ? "checkmark.circle" : "exclamationmark.circle")
                .foregroundStyle(pairing.hasPairingFile ? ElsepinTheme.statusGood : ElsepinTheme.statusWarn)
                .accessibilityIdentifier("connection.pairingStatus")
            if let pairingError {
                Text(pairingError).font(.footnote).foregroundStyle(ElsepinTheme.statusWarn)
            }
            if pairing.hasPairingFile {
                DisclosureGroup("Manage pairing") {
                    if supportsOnDevicePairing { pairOnDevice }
                    importFile
                    pasteFile
                    Button("Remove pairing file", role: .destructive) { confirmRemovePairing = true }
                        .elsepinRowAction(destructive: true)
                    Text("Use an RPPairing file from idevice_pair. SideStore files are separate.")
                        .elsepinSupportingText(.footnote)
                }.disabled(pairingChangeBlocked)
            } else {
                if supportsOnDevicePairing {
                    pairOnDevice.disabled(pairingChangeBlocked)
                }
                importFile.disabled(pairingChangeBlocked)
                DisclosureGroup("More pairing options") {
                    pasteFile
                    Text("Use an RPPairing file from idevice_pair. SideStore files are separate.")
                        .elsepinSupportingText(.footnote)
                }.disabled(pairingChangeBlocked)
            }
        } header: {
            Text("iPhone pairing")
        } footer: {
            if session.hasSession {
                Text("Stop spoofing before changing this iPhone’s pairing.")
            } else if !pairing.hasPairingFile && !supportsOnDevicePairing {
                Text("Create an RPPairing file with idevice_pair on a computer.")
            }
        }
        .elsepinSettingsRows()
        .sheet(isPresented: $showImporter) {
            PairingDocumentPicker(onPick: { url in
                showImporter = false
                guard canReplacePairing() else { return }
                do { try pairing.importPairing(from: url) }
                catch { pairingError = error.localizedDescription }
            }, onCancel: { showImporter = false }).ignoresSafeArea()
        }
        .loggedConfirmationDialog("Remove this iPhone’s pairing?", isPresented: $confirmRemovePairing, titleVisibility: .visible) {
            Button("Remove pairing", role: .destructive) {
                guard canReplacePairing() else { return }
                do { try pairing.removePairing(); pairingError = nil }
                catch { pairingError = error.localizedDescription }
            }
        } message: { Text("You’ll need to pair this iPhone again before sending another location. Saved places and routes stay here.") }
        .sheet(isPresented: $showPairOnDevice) { PairOnDeviceView().environmentObject(pairing) }
        .onChange(of: pairingChangeBlocked) { _, blocked in
            if blocked { showPairOnDevice = false }
        }
    }

    private var pairOnDevice: some View {
        Button("Pair on this iPhone", systemImage: "key") {
            pairingError = nil
            showPairOnDevice = true
        }
            .buttonStyle(ElsepinActionStyle(kind: pairing.hasPairingFile ? .secondary : .primary,
                                         immediatePress: true, compact: true, fullWidth: true))
            .accessibilityIdentifier("connection.pairOnDevice")
    }

    private var importFile: some View {
        Button("Import pairing file", systemImage: "square.and.arrow.down") {
            pairingError = nil
            showImporter = true
        }
            .buttonStyle(ElsepinActionStyle(kind: !pairing.hasPairingFile && !supportsOnDevicePairing ? .primary : .secondary,
                                         immediatePress: true, compact: true, fullWidth: true))
            .accessibilityIdentifier("connection.importPairing")
    }

    private var pasteFile: some View {
        Button("Paste pairing file", systemImage: "document.on.clipboard") {
            guard canReplacePairing() else { return }
            do { try pairing.importPairingFromClipboard(); pairingError = nil }
            catch { pairingError = error.localizedDescription }
        }.elsepinRowAction()
    }

    private func canReplacePairing() -> Bool {
        guard !pairingChangeBlocked else {
            pairingError = "Stop spoofing before changing this iPhone’s pairing."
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var library: TripLibrary
    @ObservedObject private var bin = RecentlyDeletedStore.shared

    var isRoot = false
    var onTrip: (SavedTrip) -> Void = { _ in }
    var onPlace: (SavedPlace) -> Void = { _ in }
    var onFindPlace: (() -> Void)? = nil
    var onCreateRoute: (() -> Void)? = nil

    private enum Category: String, CaseIterable {
        case pins = "Pins", routes = "Routes", areas = "Areas", favorites = "Favorites"

        var symbol: String {
            switch self {
            case .pins: "mappin"
            case .routes: "point.topleft.down.to.point.bottomright.curvepath"
            case .areas: "square.dashed"
            case .favorites: "star"
            }
        }

        var id: String { rawValue.lowercased() }
    }

    @State private var category = Category.favorites
    @Namespace private var categorySelection
    @State private var searches: [Category: String] = [:]
    @FocusState private var searchFocused: Bool
    @State private var collapsedPinFolders: Set<String> = []
    @State private var collapsedRouteFolders: Set<String> = []
    @State private var pinEditor: PinDraft?
    @State private var areaEditor: NamedAreaDraft?
    @State private var folderPlace: SavedPlace?
    @State private var deletingPlace: SavedPlace?

    private var search: String { searches[category, default: ""] }
    private var isSearching: Bool { !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var favoriteCount: Int {
        session.favorites.count + library.trips.lazy.filter(\.isFavorite).count
    }
    private var folders: [String] {
        Set(session.savedPins.compactMap(\.folder) + library.trips.compactMap(\.folder)).sorted()
    }
    private var canCreateRoute: Bool {
        onCreateRoute != nil && library.isReady && session.journey == nil && !session.isBusy
    }

    var body: some View {
        NavigationStack {
            content
                .elsepinScreen()
                .listRowSpacing(0)
                .listSectionSpacing(16 + scale.extraTextSpacing)
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .top, spacing: 0) { libraryHeader }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !searchFocused { addControl }
                }
                .loggedNavigationTitle("Library")
                .onChange(of: category) { _, _ in searchFocused = false }
                .toolbar {
                    if !isRoot {
                        ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                    }
                }
                .fullScreenCover(item: $pinEditor) { draft in PinEditor(draft: draft) }
                .fullScreenCover(item: $areaEditor) { draft in
                    NamedAreaEditor(draft: draft) { area in
                        session.replaceNamedAreas(session.namedAreas.filter { $0.id != area.id } + [area])
                    }
                }
                .sheet(item: $folderPlace) { place in
                    LibraryFolderSheet(current: place.folder, folders: folders) { session.moveFavorite(place, folder: $0) }
                }
                .loggedAlert("Delete pin?", isPresented: Binding(get: { deletingPlace != nil }, set: { if !$0 { deletingPlace = nil } })) {
                    Button("Cancel", role: .cancel) { deletingPlace = nil }
                    if let place = deletingPlace {
                        Button("Delete pin", role: .destructive) {
                            session.removeFavorite(place)
                            deletingPlace = nil
                        }
                    }
                } message: {
                    Text("\(deletingPlace?.displayName ?? "This pin") will move to Recently Deleted.")
                }
        }
    }

    private var content: some View {
        List {
            if (category == .favorites || category == .pins) && session.savedPinRecoveryCount > 0 {
                Section {
                    NavigationLink { SavedPlaceRecoveryView() } label: {
                        Label("Some saved-place data couldn't be read. Review recovery copies.", systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                    }
                }.elsepinSettingsRows()
            }
            switch category {
            case .pins:
                pins
            case .routes:
                routeSections(favoritesOnly: false)
            case .areas:
                NamedAreasSection(search: search, onEdit: editArea)
            case .favorites:
                favorites
            }
            if bin.items.contains(where: { $0.isRetained(at: Date()) }) {
                Section {
                    NavigationLink { RecentlyDeletedView() } label: {
                        Label("Recently Deleted", systemImage: "trash")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("library.recentlyDeleted")
                }.elsepinSettingsRows()
            } else if let error = bin.error {
                Section {
                    Text(error).elsepinSupportingText().foregroundStyle(ElsepinTheme.statusWarn)
                }.elsepinSettingsRows()
            }
        }
    }

    private var libraryHeader: some View {
        VStack(spacing: 8) {
            categoryNavigation
            searchField
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background { ElsepinCanvas().allowsHitTesting(false).accessibilityHidden(true) }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Search \(category.id)", text: Binding(
                get: { search },
                set: { searches[category] = $0 }
            ))
            .id(category)
            .focused($searchFocused)
            .submitLabel(.search)
            .onSubmit { searchFocused = false }
            .autocorrectionDisabled()
            .accessibilityIdentifier("library.search." + category.id)
            if !search.isEmpty {
                Button {
                    searches[category] = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier("library.search.clear")
            }
        }
        .font(.subheadline)
        .padding(.leading, 12)
        .padding(.trailing, search.isEmpty ? 12 : 0)
        .frame(minHeight: 44)
        .background(ElsepinPalette.color(.surface, style: style), in: Capsule())
    }

    @ViewBuilder private var categoryNavigation: some View {
        if typeSize.isAccessibilitySize {
            categoryMenu
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) {
                    ForEach(Category.allCases, id: \.self) { categoryCell($0) }
                }
                .padding(3)
                .elsepinGlass(.regular, allowInLowPower: false, in: Capsule())
                .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: category)
                .accessibilityIdentifier("library.category.selector")

                categoryMenu
            }
        }
    }

    private func categoryCell(_ item: Category) -> some View {
        let selected = item == category
        let count = itemCount(item)
        return Button {
            category = item
        } label: {
            Text(item.rawValue)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? .primary : .secondary)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 6)
                .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
                .background {
                    if selected {
                        Capsule()
                            .fill(ElsepinTheme.accent.opacity(0.16))
                            .matchedGeometryEffect(id: "selection", in: categorySelection)
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(ElsepinActionStyle(kind: .row))
        .accessibilityValue(count.map { $0 == 1 ? "1 item" : "\($0) items" } ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("library.category." + item.id)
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
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .elsepinGlass(.regular, allowInLowPower: false, in: Capsule())
        .accessibilityLabel("Library category")
        .accessibilityValue(category.rawValue)
        .accessibilityIdentifier("library.category")
    }

    private func itemCount(_ category: Category) -> Int? {
        switch category {
        case .pins: session.savedPins.count
        case .routes: library.isReady ? library.trips.count : nil
        case .areas: session.namedAreas.count
        case .favorites: library.isReady ? favoriteCount : nil
        }
    }

    private var addControl: some View {
        Group {
            if category == .favorites {
                Menu {
                    Button("Add favorite pin", systemImage: "mappin") { addPin(favorite: true) }
                        .disabled(session.savedPins.count >= 1000)
                    if let onCreateRoute {
                        Button("Create a route", systemImage: Category.routes.symbol, action: onCreateRoute)
                            .disabled(!canCreateRoute)
                    }
                } label: {
                    addIcon
                }
                .accessibilityLabel("Add to Library")
            } else {
                Button {
                    switch category {
                    case .pins: addPin()
                    case .routes: onCreateRoute?()
                    case .areas: editArea(nil)
                    case .favorites: break
                    }
                } label: {
                    addIcon
                }
                .disabled(addDisabled)
                .accessibilityLabel(addTitle)
            }
        }
        .buttonStyle(ElsepinActionStyle(kind: .row))
        .frame(width: 48, height: 48)
        .accessibilityIdentifier("library.add." + category.id)
        .padding(.trailing, 20)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var addIcon: some View {
        Image(systemName: "plus")
            .font(.body.weight(.semibold))
            .foregroundStyle(ElsepinTheme.accent)
            .frame(width: 48, height: 48)
            .elsepinGlass(.interactive, allowInLowPower: false, in: Circle())
    }

    private var addTitle: String {
        switch category {
        case .pins: "Add pin"
        case .routes: "Create a route"
        case .areas: "Draw a named area"
        case .favorites: "Add to Library"
        }
    }

    private var addDisabled: Bool {
        switch category {
        case .pins: session.savedPins.count >= 1000
        case .routes: !canCreateRoute
        case .areas: session.namedAreas.count >= 100
        case .favorites: false
        }
    }

    private func addPin(favorite: Bool = false) {
        let draft = PinDraft(place: nil, center: session.pin ?? session.simulated ?? session.realCoordinate)
        draft.favorite = favorite
        pinEditor = draft
    }

    private func editArea(_ area: NamedArea?) {
        areaEditor = NamedAreaDraft(area: area, center: session.pin ?? session.simulated ?? session.realCoordinate)
    }

    @ViewBuilder private var pins: some View {
        let query = SavedNameSearch.Query(search)
        let shownPins = session.savedPins.filter { query.matches(fields: [$0.displayName, $0.folder ?? ""]) }
        let groups = Dictionary(grouping: shownPins, by: \.folder)
        if shownPins.isEmpty {
            Section {
                Text(isSearching ? "No matching pins" : "No pins").elsepinSupportingText()
            }.elsepinSettingsRows()
        }
        if let unfiled = groups[nil] {
            Section {
                ForEach(unfiled) { pinRow($0) }
            }.elsepinSettingsRows()
        }
        ForEach(groups.keys.compactMap { $0 }.sorted(), id: \.self) { folder in
            LibraryFolderSection(title: folder, identifier: "library.pinFolder." + folder,
                                 collapsedFolders: $collapsedPinFolders, revealsMatches: isSearching) {
                ForEach(groups[folder] ?? []) { pinRow($0) }
            }
        }
    }

    @ViewBuilder private var favorites: some View {
        let query = SavedNameSearch.Query(search)
        let pins = session.favorites.filter { query.matches(fields: [$0.displayName, $0.folder ?? ""]) }
        let matchingRoutes = library.trips.contains { $0.isFavorite && query.matches(trip: $0) }
        if !pins.isEmpty {
            Section("Pins") {
                ForEach(pins) { pinRow($0) }
            }.elsepinSettingsRows()
        }
        if library.isReady, pins.isEmpty, !matchingRoutes {
            if isSearching {
                Section {
                    Text("No matching favorites").elsepinSupportingText()
                }.elsepinSettingsRows()
            } else if session.journey == nil, !session.isBusy {
                Section {
                    emptyFavoriteActions
                }.elsepinSettingsRows()
            }
        }
        routeSections(favoritesOnly: true)
    }

    @ViewBuilder private var emptyFavoriteActions: some View {
        if session.savedPins.isEmpty && library.trips.isEmpty {
            VStack(spacing: 4) {
                Button {
                    if let onFindPlace { onFindPlace() } else { addPin(favorite: true) }
                } label: {
                    Label(onFindPlace == nil ? "Add pin" : "Find a place",
                          systemImage: onFindPlace == nil ? "plus" : "magnifyingglass")
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 44)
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
            .padding(.vertical, 8)
        } else if !session.savedPins.isEmpty {
            Button("Browse pins", systemImage: Category.pins.symbol) { category = .pins }
                .frame(minHeight: 44)
        } else {
            Button("Browse routes", systemImage: Category.routes.symbol) { category = .routes }
                .frame(minHeight: 44)
        }
    }

    private func routeSections(favoritesOnly: Bool) -> some View {
        SavedTripsSection(onChoose: onTrip, favoritesOnly: favoritesOnly, search: search,
                          folders: folders, collapsedFolders: $collapsedRouteFolders)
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
                        if let folder = place.folder, category == .favorites {
                            Text(folder).elsepinSupportingText(.footnote)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
                    Button("Delete pin", systemImage: "trash", role: .destructive) { deletingPlace = place }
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
