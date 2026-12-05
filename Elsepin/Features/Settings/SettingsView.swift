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
                    Section("Connectivity") {
                        NavigationLink { ConnectionSettingsView() } label: { SettingsConnectionSummary() }
                            .accessibilityIdentifier("settings.connection")
                        #if ELSEPIN_TUNNEL_SIGNING_CHECK
                        developmentVPNLink
                        #endif
                        setting(.remoteFindMy)
                    }.elsepinSettingsRows()
                    Section("Display & alerts") {
                        setting(.minimizeMap, value: preferences.mapInterface.isMinimized ? "On" : "Off")
                        setting(.activity, value: preferences.liveActivities ? "On" : "Off")
                        setting(.widgets)
                        setting(.notifications)
                    }.elsepinSettingsRows()
                    Section("Movement") {
                        setting(.speeds)
                        setting(.shortcuts)
                        setting(.recovery)
                    }.elsepinSettingsRows()
                    Section("Data & privacy") {
                        setting(.privacy)
                        setting(.backup)
                    }.elsepinSettingsRows()
                    Section("Troubleshooting") {
                        setting(.report)
                        setting(.diagnostics)
                        setting(.experimental)
                    }.elsepinSettingsRows()
                    Section("Elsepin") {
                        setting(.updates, value: updates.availableUpdate == nil ? nil : "New")
                        setting(.about)
                    }.elsepinSettingsRows()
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
                        Section("Results") {
                            #if ELSEPIN_TUNNEL_SIGNING_CHECK
                            if vpnMatches { developmentVPNLink }
                            #endif
                            ForEach(matches) { setting($0) }
                        }.elsepinSettingsRows()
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

    #if ELSEPIN_TUNNEL_SIGNING_CHECK
    private var developmentVPNLink: some View {
        NavigationLink { DevelopmentTunnelSettingsView() } label: {
            HStack(spacing: 12) {
                ElsepinSettingsIcon(symbol: "lock.shield")
                Text("Development VPN (Experimental)").foregroundStyle(.primary)
            }.frame(minHeight: 44)
        }.accessibilityIdentifier("settings.vpn")
    }
    #endif

    private var settingsIdentity: some View {
        Section {
            HStack(alignment: .top, spacing: 12) {
                Button { showAppearance = true } label: {
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                        : AnyLayout(HStackLayout(spacing: 16))
                    HStack(spacing: 8) {
                        layout {
                            ElsepinAppIconPreview(selection: preferences.iconSelection, size: 70)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 4 + scale.extraTextSpacing) {
                                Text("Appearance").elsepinTitle().foregroundStyle(.primary)
                                Text(preferences.visualStyle.title + " · " + (preferences.glassPanel ? "Glass" : "Solid"))
                                    .elsepinSupportingText()
                            }.fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("settings.appearance")
                minimizeCircle
            }
            .padding(.vertical, 16)
        }.elsepinSettingsRows()
    }

    private var minimizeCircle: some View {
        let enabled = preferences.mapInterface.isMinimized
        return Button { preferences.mapInterface.isMinimized.toggle() } label: {
            Image(systemName: enabled ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left")
                .font(.body.weight(.semibold))
                .foregroundStyle(enabled ? ElsepinTheme.onAccent : ElsepinTheme.accent)
                .frame(width: 44, height: 44)
                .background(enabled ? ElsepinTheme.accent : ElsepinTheme.accent.opacity(0.12), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Minimize UI")
        .accessibilityValue(enabled ? "On" : "Off")
        .accessibilityAddTraits(enabled ? .isSelected : [])
        .accessibilityIdentifier("settings.minimize.toggle")
    }

    @ViewBuilder private func setting(_ item: SettingsDestination, value: String? = nil) -> some View {
        let link = NavigationLink { destination(for: item) } label: {
            HStack(spacing: 12) {
                ElsepinSettingsIcon(symbol: item.symbol)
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
        if item == .minimizeMap {
            link.accessibilityIdentifier("settings.minimize")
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

private struct SettingsConnectionSummary: View {
    @Environment(\.interfaceScale) private var scale
    @EnvironmentObject private var session: SpoofSession
    var body: some View {
        ForegroundTimeline { _ in
            HStack(spacing: 12) {
                ElsepinSettingsIcon(symbol: "antenna.radiowaves.left.and.right")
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
            SetupFlowView(initialStep: SetupGate.initialStep(hasPairingFile: pairing.hasPairingFile), onFinished: {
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
                    Button("Save tunnel IP", action: saveTunnelAddress)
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
            .frame(minHeight: 44)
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
    private enum Category: String, CaseIterable { case favorites = "Favorites", pins = "Pins", routes = "Routes", areas = "Areas" }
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
        return List {
            Section {
                if typeSize.isAccessibilitySize { categoryPicker.pickerStyle(.menu).labelsHidden() }
                else { categoryPicker.pickerStyle(.segmented) }
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            if (category == .pins || (category == .routes && library.isReady)) && !visibleFolders.isEmpty {
                Section {
                    Picker("Folder", selection: $selectedFolder) {
                        Text("All saved items").tag(String?.none)
                        ForEach(visibleFolders, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                }.elsepinSettingsRows()
            }
            if category == .favorites || category == .pins {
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
                        }.frame(minHeight: 44)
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
            if category == .favorites || category == .routes {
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
    private var categoryPicker: some View {
        Picker("Library category", selection: $category) {
            ForEach(Category.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.frame(minHeight: 44).accessibilityIdentifier("library.category")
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
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            Button { onPlace(place); if !isRoot { dismiss() } } label: {
                HStack(spacing: 12) {
                    if !typeSize.isAccessibilitySize { SavedPlaceBadge(symbol: place.symbol, tint: place.tint, emoji: place.emoji) }
                    VStack(alignment: .leading, spacing: 4 + scale.extraTextSpacing) {
                        Text(place.displayName).font(.body.weight(.semibold)).foregroundStyle(.primary)
                        if let folder = place.folder, selectedFolder == nil || category == .favorites {
                            Text(folder).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                }.padding(.vertical, 4)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.borderless)
                .accessibilityLabel(place.displayName)
                .accessibilityValue(place.folder ?? "")
            HStack(spacing: 4) {
                Button { session.togglePinFavorite(place) } label: {
                    Image(systemName: place.isFavorite ? "star.fill" : "star")
                        .font(.system(size: 18, weight: .medium))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }.buttonStyle(.borderless)
                    .accessibilityLabel(place.isFavorite ? "Unfavorite \(place.displayName)" : "Favorite \(place.displayName)")
                Menu {
                    Button("Edit pin", systemImage: "pencil") { pinEditor = PinDraft(place: place, center: place.coordinate) }
                    Button("Move to folder…", systemImage: "folder") { folderPlace = place }
                    Button("Delete pin", role: .destructive) { deletingPlace = place }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }.buttonStyle(.borderless)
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
}
