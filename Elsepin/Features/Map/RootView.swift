import SwiftUI
import UIKit

struct RootView: View {
    @Binding private var opensMapAfterWelcome: Bool
    @Binding var incomingShortcut: ElsepinShortcut?
    @Binding var incomingSessionDetails: Bool
    @State private var showSessionDetails = false
    @State private var mapPreview: RoutePlace?
    @State private var mapToolsHeight: CGFloat = 0
    @EnvironmentObject private var privacy: AppPrivacyController
    @EnvironmentObject private var reset: AppResetController
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.elsepinVisualStyle) private var visualStyle
    @StateObject private var planner: RoutePlanner
    @StateObject private var tripLibrary: TripLibrary
    private enum RootTab: String { case map, library, settings }
    @SceneStorage("shift.selectedTab") private var selectedTab = RootTab.map
    @State private var tour: SpotlightStep?
    @State private var drawAfterPlanner = false
    @State private var notice: String?
    @State private var noticeID = UUID()
    @StateObject private var gpxImport = GPXImportReviewModel()
    @State private var pendingGPX: GPXSelection?

    @MainActor
    init(incomingShortcut: Binding<ElsepinShortcut?>, incomingSessionDetails: Binding<Bool>,
         opensMapAfterWelcome: Binding<Bool> = .constant(false), tripLibrary: TripLibrary? = nil,
         planner: RoutePlanner? = nil) {
        _planner = StateObject(wrappedValue: planner ?? RoutePlanner())
        _opensMapAfterWelcome = opensMapAfterWelcome
        _incomingShortcut = incomingShortcut
        _incomingSessionDetails = incomingSessionDetails
        _tripLibrary = StateObject(wrappedValue: tripLibrary ?? TripLibrary(deferredLoad: true))
    }

    var body: some View {
        presentedTabs
        .modifier(SessionSafetyPresenter(canPresent: !planner.isPresented && !showSessionDetails && !gpxImport.isPresented))
        .onChange(of: tour) { _, step in
            selectedTab = step?.destination == nil ? .map : .settings
        }
        .onChange(of: selectedTab) { _, tab in
            if tour?.destination != nil && tab != .settings { tour = nil }
        }
        .onChange(of: session.hasSession) { _, active in if active { tour = nil } }
        .onReceive(NotificationCenter.default.publisher(for: .elsepinImportGPX), perform: importGPX)
        .sheet(isPresented: $gpxImport.isPresented, onDismiss: {
            gpxImport.cancel()
            guard let selection = pendingGPX else { return }
            pendingGPX = nil
            guard !reset.isResetting, tripLibrary.isCurrentWorkspace,
                  session.journey == nil, !session.isBusy, !planner.isDrawing, !planner.isPresented else { return }
            selectedTab = .map
            planner.useCustom(selection.points.map(\.coordinate), source: .gpx, name: selection.name)
            if let error = planner.error { session.lastError = error }
        }) {
            GPXImportReviewView(model: gpxImport) { pendingGPX = $0 }
        }
        .onDisappear { gpxImport.cancel(); pendingGPX = nil }
        .onChange(of: reset.isResetting) { _, resetting in if resetting { gpxImport.cancel(); pendingGPX = nil } }
        .onChange(of: incomingSessionDetails) { _, _ in openShortcutIfAllowed() }
        .onChange(of: incomingShortcut) { _, _ in openShortcutIfAllowed() }
        .onChange(of: privacy.canOpenContent) { _, _ in openShortcutIfAllowed() }
        .loggedAlert("Session needs attention", isPresented: Binding(
            get: { session.lastError != nil },
            // Alert actions already clear the error. Don't publish a second
            // nil while SwiftUI reconciles the native alert's dismissal.
            set: { if !$0, session.lastError != nil { session.lastError = nil } }
        )) {
            Button("Connection details") {
                session.lastError = nil
                incomingSessionDetails = true
            }
            Button("OK", role: .cancel) { session.lastError = nil }
        } message: { Text(session.lastError ?? "") }
        .overlay(alignment: .center) { noticeOverlay }
        .task(id: noticeID) { await dismissNoticeAfterDelay() }
    }

    private var navigationTabs: some View {
        tabs.modifier(ElsepinTabBarBehavior())
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ElsepinCanvas())
            .tint(ElsepinPalette.color(.accent, style: visualStyle))
            .environmentObject(planner)
            .environmentObject(tripLibrary)
    }

    private var presentedTabs: some View {
        navigationTabs
        .allowsHitTesting(tour == nil || tour?.destination != nil)
        .accessibilityHidden(tour != nil && tour?.destination == nil)
        .overlayPreferenceValue(TourSearchBounds.self) { search in
            if let step = tour, step.destination == nil {
                MapSpotlight(step: step, search: search, skip: { tour = nil },
                             advance: { tour = SpotlightStep(rawValue: step.rawValue + 1) })
            }
        }
        .fullScreenCover(isPresented: $planner.isPresented, onDismiss: {
            if session.journey == nil && !drawAfterPlanner { planner.rememberDraft(in: session) }
            planner.discardDraft()
            if drawAfterPlanner {
                drawAfterPlanner = false
                NotificationCenter.default.post(name: .elsepinDrawRoute, object: nil)
            }
        }) {
            RoutePlannerSheet(onDraw: { drawAfterPlanner = true }).environmentObject(planner).environmentObject(tripLibrary)
                .environment(\.elsepinEditorEmbedded, true)
        }
        .onAppear {
            if opensMapAfterWelcome {
                selectedTab = .map
                opensMapAfterWelcome = false
                if SpotlightStep.offerAfterWelcome && !session.hasSession { tour = .search }
            }
            #if ELSEPIN_UI_TESTING && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("--start-spotlight") && tour == nil {
                tour = .search
            }
            #endif
            DeveloperLogStore.shared.record("screen_opened", ["screen": "Map"])
            publishWidgets()
            openShortcutIfAllowed()
        }
        .task { await tripLibrary.loadIfNeeded() }
        .onChange(of: tripLibrary.loadState) { _, _ in
            publishWidgets()
            openShortcutIfAllowed()
        }
        .onChange(of: session.savedPins) { _, _ in publishWidgets() }
        .onChange(of: tripLibrary.trips) { _, _ in publishWidgets() }
        .sheet(isPresented: $showSessionDetails) {
            NavigationStack { ConnectionDetailsView().toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { showSessionDetails = false } }
            } }.presentationDetents([.large])
        }
    }

    private func importGPX(_ note: Notification) {
        guard !reset.isResetting else { return }
        guard let url = note.object as? URL else { return }
        guard session.journey == nil, !session.isBusy, !planner.isDrawing, !planner.isPresented else {
            session.lastError = "Close the current editor and end any moving route before importing a GPX file."
            return
        }
        gpxImport.start(url)
    }

    @ViewBuilder private var noticeOverlay: some View {
        if let notice {
            Text(notice)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.primary)
                .padding(.horizontal, 20).padding(.vertical, 14)
                .background(Color(uiColor: .systemGray5), in: RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
                .frame(maxWidth: 290)
                .padding(24)
                .allowsHitTesting(false)
                .transition(.opacity)
        }
    }

    private func dismissNoticeAfterDelay() async {
        guard let notice else { return }
        UIAccessibility.post(notification: .announcement, argument: notice)
        do { try await Task.sleep(nanoseconds: 2_500_000_000) } catch { return }
        DeveloperLogStore.shared.record("popup_dismissed", ["message": notice])
        withAnimation(.easeOut(duration: 0.15)) { self.notice = nil }
    }

    // Keep the tab tree small enough for Debug/simulator type checking. These
    // callbacks still act on the same RootView-owned planner and library.
    private var tabs: some View {
        TabView(selection: $selectedTab) {
            Tab("Map", systemImage: "map.fill", value: RootTab.map) {
                MapTabContent(incomingPlace: $mapPreview,
                    toolsHeight: $mapToolsHeight,
                    isVisible: selectedTab == .map && !planner.isPresented && !showSessionDetails && privacy.canOpenContent,
                    isDrawing: planner.isDrawing, showNotice: showNotice)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        if session.joystickActive && !planner.isDrawing {
                            Menu {
                                Button("Library", systemImage: "square.stack.fill") { selectedTab = .library }
                                Button("Settings", systemImage: "gearshape.fill") { selectedTab = .settings }
                            } label: {
                                Image(systemName: "map.fill").frame(width: 48, height: 44)
                                    .elsepinGlass(.mapControl, in: Capsule())
                            }
                            .accessibilityLabel("Map, switch tab")
                        }
                    }
                    .toolbar(planner.isDrawing || session.joystickActive ? .hidden : .visible, for: .tabBar)
                    .modifier(ElsepinTabBarSurface())
            }
            Tab("Library", systemImage: "square.stack.fill", value: RootTab.library) {
                PlacesView(isRoot: true, onTrip: openSavedTrip, onPlace: openSavedPin,
                           onCreateRoute: createRoute)
                    .modifier(ElsepinTabBarSurface())
            }
            Tab("Settings", systemImage: "gearshape.fill", value: RootTab.settings) {
                SettingsView(isRoot: true, guide: $tour)
                    .modifier(ElsepinTabBarSurface())
            }
        }
    }

    private func openSavedTrip(_ trip: SavedTrip) {
        guard tripLibrary.isReady else { return }
        guard session.journey == nil, !session.isBusy else { showNotice("End the current route before opening another."); return }
        selectedTab = .map
        planner.useSaved(trip)
    }
    private func openSavedPin(_ place: SavedPlace) {
        guard session.journey == nil, !session.isBusy else { showNotice("End the current route before choosing another place."); return }
        selectedTab = .map
        planner.discardPreparedRoute()
        session.selectPin(place.coordinate, name: place.displayName)
        mapPreview = RoutePlace(name: place.name, coordinate: place.coordinate)
    }
    private func createRoute() {
        guard tripLibrary.isReady else { showNotice("Wait for saved routes to finish loading before creating a library route."); return }
        guard session.journey == nil, !session.isBusy, !planner.isDrawing else { showNotice("End the current route or close its editor before creating another."); return }
        selectedTab = .map
        planner.discardDraft()
        planner.savesToLibraryOnCompletion = true
        planner.isPresented = true
    }

    private func openShortcutIfAllowed() {
        // Let the map install its preview receiver before consuming a cold-start link.
        DispatchQueue.main.async {
            guard privacy.canOpenContent, !reset.isResetting, tripLibrary.isCurrentWorkspace else { return }
            if incomingSessionDetails {
                incomingSessionDetails = false
                guard !planner.isPresented, !planner.isDrawing else {
                    showNotice("Close the route editor, then tap the status at the top of the map."); return
                }
                selectedTab = .map
                showSessionDetails = true
                return
            }
            guard let shortcut = incomingShortcut else { return }
            // Keep route widget requests pending until the disk snapshot is
            // available. An unread library is not a deleted saved route.
            if shortcut.kind != .place, !tripLibrary.isReady {
                if tripLibrary.loadState == .failed {
                    selectedTab = .library
                    showNotice("Saved routes couldn't be loaded. Retry in Library to open this route.")
                }
                return
            }
            incomingShortcut = nil
            guard !planner.isPresented, !planner.isDrawing else {
                showNotice("Close the open editor or menu, then tap the widget again."); return
            }
            selectedTab = .map
            switch shortcut.kind {
            case .place:
                guard let place = HomeWidgetPublisher.place(for: shortcut.id, among: session.savedPins) else { showNotice("That saved place is no longer available."); return }
                planner.discardPreparedRoute()
                session.selectPin(place.coordinate, name: place.displayName)
                mapPreview = RoutePlace(name: place.name, coordinate: place.coordinate)
            case .trip:
                guard session.journey == nil, !session.isBusy else { showNotice("Stop the current route before preparing another route."); return }
                guard let trip = tripLibrary.trips.first(where: { $0.id == shortcut.id }) else { showNotice("That saved trip is no longer available."); return }
                planner.useSaved(trip)
            case .tripStart:
                guard let trip = tripLibrary.trips.first(where: { $0.id == shortcut.id }), let start = trip.points.first else {
                    showNotice("That saved route is no longer available."); return
                }
                planner.discardPreparedRoute()
                session.selectPin(start.coordinate, name: trip.originName)
                mapPreview = RoutePlace(name: trip.originName, coordinate: start.coordinate)
            }
            // Selecting a pin must never send a location, cancel an active route,
            // or start a session. Only the explicit Teleport/Start controls do that.
            if shortcut.kind != .trip { showNotice("Pin ready. Tap Teleport to pin when you want to move.") }
        }
    }

    private func publishWidgets() {
        guard !reset.isResetting, tripLibrary.isReady, !DevModeController.shared.switching else { return }
        _ = HomeWidgetPublisher.publish(places: session.savedPins, trips: tripLibrary.trips)
    }
    private func showNotice(_ message: String) {
        DeveloperLogStore.shared.record("popup_requested", ["message": message])
        withAnimation(.easeOut(duration: 0.15)) { notice = message }
        noticeID = UUID()
    }
}

private struct MapTabContent: View {
    @Binding var incomingPlace: RoutePlace?
    @Binding var toolsHeight: CGFloat
    let isVisible: Bool
    let isDrawing: Bool
    let showNotice: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var trayFrame = CGRect.zero

    var body: some View {
        MapHomeView(isVisible: isVisible, incomingPlace: $incomingPlace,
                    onToolsHeightChange: { toolsHeight = $0 },
                    toolsHeight: toolsHeight, trayFrame: trayFrame)
        // Preserve a fixed map viewport while the overlay's content changes.
        .overlay(alignment: .bottom) {
            if !isDrawing {
                GeometryReader { geometry in
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        BottomControlsView(showNotice: showNotice,
                            controlsEnabled: isVisible,
                            availableHeight: max(0, geometry.size.height - toolsHeight - 38))
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { trayFrame = $0 }
                    }
                    .padding(.horizontal, 16)
                    // Preserve the map attribution/legal strip below the tray.
                    // The tab shell already reserves space below this geometry.
                    // Subtracting it again would float the tray too high and
                    // squeeze the large-text details into an unusable sliver.
                    .padding(.bottom, 30)
                }
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

private struct ElsepinTabBarBehavior: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            // Map gestures must never collapse or move the navigation targets.
            content.tabBarMinimizeBehavior(.never)
        } else {
            content
        }
    }
}

private struct ElsepinTabBarSurface: ViewModifier {
    @EnvironmentObject private var preferences: SessionPreferences
    @Environment(\.elsepinVisualStyle) private var visualStyle
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        // Keep each tab's navigation stack mounted while its bar changes material.
        content.background {
            tabBarAppearance.allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    @ViewBuilder private var tabBarAppearance: some View {
        if reduceTransparency || contrast == .increased {
            Color.clear
                .toolbarBackground(ElsepinPalette.color(.surface, style: visualStyle), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        } else if !preferences.glassPanel {
            Color.clear
                .toolbarBackground(.regularMaterial, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        } else if #available(iOS 26.0, *) {
            Color.clear
        } else {
            Color.clear
                .toolbarBackground(.bar, for: .tabBar)
                .toolbarBackground(.automatic, for: .tabBar)
        }
    }
}

/// Status text only needs a clock while its screen is visible. Session work
/// continues independently; returning to the view evaluates real timestamps.
struct ForegroundTimeline<Content: View>: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var visible = false
    var enabled = true
    @ViewBuilder var content: (Date) -> Content

    var body: some View {
        TimelineView(ForegroundSchedule(paused: !visible || scenePhase != .active || !enabled)) { context in
            content(context.date)
        }
        .onAppear { visible = true }
        .onDisappear { visible = false }
    }
}

private struct ForegroundSchedule: TimelineSchedule {
    var paused: Bool
    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
        // One entry refreshes the text at a lifecycle transition, with no
        // subsequent timer events until the screen is active again.
        if paused { return AnySequence([startDate]) }
        return AnySequence(PeriodicTimelineSchedule(from: startDate, by: 1).entries(from: startDate, mode: mode))
    }
}

struct StatusBarView: View {
    var isVisible = true
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: SpoofSession
    @ObservedObject private var remote = RemoteFindMyController.shared
    @ObservedObject private var computer = CompanionClient.shared
    @State private var showDetails = false

    private var showsUpdateAge: Bool {
        typeSize != .accessibility5 || session.journey == nil || session.effectivePhase != .active
    }

    var body: some View {
        ForegroundTimeline(enabled: isVisible && !showDetails && (session.lastConfirmedAt != nil || computer.activityStatus != nil)) { _ in
            let phase = session.effectivePhase
            Button { showDetails = true } label: {
            HStack(spacing: 8) {
                Image(systemName: session.showsClosedSessionNotice ? "info.circle" : phase.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(session.showsClosedSessionNotice ? Color.secondary : phase.color)
                VStack(alignment: .leading, spacing: 3) {
                    statusText
                    if !typeSize.isAccessibilitySize {
                        if remote.enabled && remote.paired && session.remoteCheckSessionRequested {
                            Text(remote.state.title).font(.footnote)
                                .foregroundStyle(remote.state == .match ? Color.green : Color.secondary)
                        } else if let status = computer.activityStatus {
                            Text(status.title(at: Date())).font(.footnote).foregroundStyle(.secondary)
                        }
                        if session.lastConfirmedAt == nil, phase == .unverified {
                            Text(session.showsClosedSessionNotice ? "Not running · Tap for details" : "Last location may still be set")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if session.lowPower {
                    Image(systemName: "battery.25percent").foregroundStyle(ElsepinTheme.statusWarn)
                        .accessibilityLabel("Low Power Mode")
                }
                if phase == .connecting || phase == .stopping { ProgressView().controlSize(.small) }
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "chevron.forward").font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 7)
            .frame(minHeight: 46)
            .elsepinGlass(.mapLabel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }.buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(session.statusTitle)
            .accessibilityValue(session.lastConfirmedAt.map { "Updated \($0.formatted(date: .omitted, time: .standard))" } ?? "No confirmed update")
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Open connection details")
            .accessibilityAction { showDetails = true }
            .accessibilityIdentifier("map.connectionStatus")
        }
        .sheet(isPresented: $showDetails) {
            NavigationStack { ConnectionDetailsView().toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { showDetails = false } }
            } }.presentationDetents([.medium, .large])
        }
    }

    @ViewBuilder private var statusText: some View {
        let title = Text(typeSize.isAccessibilitySize ? compactStatusTitle : session.statusTitle)
            .font(typeSize.isAccessibilitySize ? .caption2.weight(.semibold) : .subheadline.weight(.semibold))
        if session.stopResult == nil, showsUpdateAge, let last = session.lastConfirmedAt {
            let age = typeSize.isAccessibilitySize
                ? Text(verbatim: last.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated)))
                : Text("Updated \(last, style: .relative)")
            let updated = age
                .font(typeSize.isAccessibilitySize ? .caption2 : .footnote)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    title.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    updated.fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: 3) {
                    title
                    updated
                }
            }
        } else {
            title
        }
    }

    private var compactStatusTitle: String {
        if session.status.isDropped && session.hasSession { return "Connection lost" }
        if session.recoveringRoute && session.isBusy { return "Reconnecting route" }
        if session.restoredRouteAwaitingConnection {
            return session.automaticRecoveryPending ? "Waiting to resume" : "Route paused"
        }
        if session.status.isDropped && !session.hasSession { return "Couldn’t start" }
        if session.showsClosedSessionNotice { return "Session ended" }
        switch session.effectivePhase {
        case .active: return "Update sent"
        case .connecting: return "Connecting"
        case .reconnecting: return "Reconnecting"
        case .stopping: return "Stopping"
        case .unverified: return "Check status"
        case .disconnected: return "Disconnected"
        case .idle: return session.statusTitle
        }
    }
}

struct BottomControlsView: View {
    @Environment(\.interfaceScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var planner: RoutePlanner
    @EnvironmentObject private var preferences: SessionPreferences
    let showNotice: (String) -> Void
    var controlsEnabled = true
    var availableHeight: CGFloat = .infinity
    @State private var collapsed = false
    @State private var routeDetailsCollapsed = false
    @State private var showMovementSheet = false
    @State private var showRecovery = false
    @State private var handleDrag = ControlTrayDrag()
    @GestureState private var handleTouchActive = false
    @State private var detailHeight: CGFloat = 0
    @State private var simplePinEditor: PinDraft?
    private var compactMapTray: Bool { scale.usesCompactLayout && !typeSize.isAccessibilitySize }
    private var activeTrayInset: CGFloat { 16 }
    private var traySpacing: CGFloat { scale.compactMetric(regular: 10, compact: 4, textSize: typeSize) }
    private let activeTrayRadius: CGFloat = 27
    private var activeActionRadius: CGFloat { activeTrayRadius - activeTrayInset }
    private var compactJourneyControls: Bool { typeSize == .accessibility5 }

    private var canCollapse: Bool {
        // Pin/held-location details are already compact. Only substantial
        // preview/joystick content needs the separate collapse control.
        planner.preparedRoute != nil || session.joystickActive
    }
    private var expansion: CGFloat {
        guard canCollapse else { return 1 }
        let base: CGFloat = collapsed ? 0 : 1
        return min(1, max(0, base - CGFloat(handleDrag.translation) / max(80, detailHeight)))
    }

    private var interactionsAvailable: Bool {
        controlsEnabled && scenePhase == .active && !showMovementSheet && !showRecovery && session.journey == nil
    }

    private var joystickInputEnabled: Bool { interactionsAvailable && !handleTouchActive }

    var body: some View {
        let address = previewAddress
        VStack(spacing: traySpacing) {
            if session.clearUnconfirmed && !session.isStopping {
                Text(SpoofSession.stoppedNote).font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if preferences.mapInterface.isSimple {
                simplePanel
            } else if preferences.mapInterface.isMinimized {
                minimizedPanel
            } else if session.journey != nil {
                compactJourneyPanel
            } else {
            if session.joystickActive && collapsed {
                JoystickPad(radius: 27, inputEnabled: joystickInputEnabled) { session.updateJoystick(vector: $0) }
#if ELSEPIN_UI_TESTING
                    .modifier(ValidationJoystickTrayProbe(point: session.simulated.map { RoutePoint($0) }))
#endif
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            VStack(spacing: 0) {
                if let address {
                    // Wrap the full address and scroll its details on shorter screens.
                    // Primary actions keep their space below the scrolling region.
                    ViewThatFits(in: .vertical) {
                        previewAddressRow(title: address.title, address: address.value)
                            .fixedSize(horizontal: false, vertical: true)
                        ScrollView {
                            previewAddressRow(title: address.title, address: address.value)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .accessibilityIdentifier("map.pinAddressDetails")
                    }
                    .padding(.vertical, 4)
                } else {
                    if planner.preparedRoute != nil && !session.joystickActive {
                        if !collapsed { preparedHeader }
                    } else {
                        collapsibleDetails
                    }
                }
                VStack(spacing: traySpacing) {
                    if collapsed, planner.preparedRoute != nil, !session.joystickActive {
                        let layout = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
                        layout {
                            primaryActions
                            preparedOptions
                        }
                    } else {
                        primaryActions
                    }
                    if session.effectivePhase == .disconnected || session.effectivePhase == .unverified {
                        SessionRetryButton().font(.caption.weight(.semibold))
                    }
                    let shortcutsLayout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 4))
                    if planner.preparedRoute == nil || session.joystickActive {
                        HStack(alignment: .center, spacing: 4) {
                            shortcutsLayout { trayItems }
                            if canCollapse { panelHandle }
                        }
                    }
                }
                .padding(.bottom, 4)
                .fixedSize(horizontal: false, vertical: address != nil)
                .layoutPriority(address == nil ? 0 : 1)
            }
            .padding(.horizontal, activeTrayInset)
            .padding(.top, scale.compactMetric(regular: 12, compact: 6, textSize: typeSize))
            .frame(maxHeight: address == nil ? nil : availableHeight)
            .fixedSize(horizontal: false, vertical: address != nil)
            .modifier(ControlPanelStyle())
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("map.actionTray")
            .shadow(color: .black.opacity(0.12), radius: 20, y: 8)
            }
        }
        .sheet(isPresented: $showMovementSheet) { MovementControlsSheet() }
        .sheet(item: $simplePinEditor) { draft in
            PinEditor.presented(draft)
        }
        .sheet(isPresented: $showRecovery) {
            NavigationStack {
                TripRecoveryView().toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { showRecovery = false } } }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _ in interruptHandle() }
        .onChange(of: canCollapse) { _, available in if !available { setCollapsed(false) } }
        .onChange(of: handleTouchActive) { _, active in
            if !active {
                // A canceled drag returns to its previous anchor; only onEnded commits.
                withAnimation(interactionsAvailable ? panelAnimation : nil) { handleDrag.gestureDidReset() }
            }
        }
        .onChange(of: interactionsAvailable) { _, available in if !available { interruptHandle() } }
        .onChange(of: session.pinSelectionID) { _, selection in
            planner.cancelPendingPreview(unlessMatching: selection)
        }
        .onChange(of: preferences.mapInterface.isSimple) { _, simple in
            if !simple { planner.cancelPendingPreview() }
        }
        .onChange(of: session.activeRoute?.id) { _, _ in routeDetailsCollapsed = false }
        .onChange(of: reduceMotion) { _, _ in interruptHandle() }
        .onChange(of: preferences.mapInterface.isMinimized) { _, _ in
            if session.joystickActive { session.updateJoystick(vector: .zero) }
            interruptHandle()
        }
        .onAppear { if !handleTouchActive { handleDrag.gestureDidReset() } }
        .onDisappear { interruptHandle() }
    }

    private var collapsibleDetails: some View {
        // Keep the same details in the tree throughout the drag. Only their
        // visible height changes; the map and its coordinate space never resize.
        expandedDetails
            .padding(.vertical, 4)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                guard height.isFinite, height >= 0, height != detailHeight else { return }
                interruptHandle()
                detailHeight = height
            }
            .frame(height: detailHeight > 0 ? detailHeight * expansion : nil, alignment: .bottom)
            .opacity(expansion)
            .clipped()
            .allowsHitTesting((!canCollapse || !collapsed) && !handleTouchActive)
            .accessibilityHidden(canCollapse && collapsed)
    }

    /// Simple keeps one card at a time. It reuses the existing route panel, so
    /// progress, Pause/Resume and Stop are the shipped commands, not copies.
    @ViewBuilder private var simplePanel: some View {
        if session.journey != nil {
            compactJourneyPanel
        } else if planner.preparedRoute != nil {
            simplePreparedCard
        } else if session.joystickActive {
            VStack(spacing: traySpacing) {
                HStack(spacing: 8) {
                    Button { session.stopJoystick() } label: {
                        Label("Close joystick", systemImage: "gamecontroller")
                    }.buttonStyle(ElsepinActionStyle(kind: .secondary, compact: true))
                    Spacer(minLength: 0)
                    JoystickPad(radius: 27, inputEnabled: joystickInputEnabled) { session.updateJoystick(vector: $0) }
                }
                if session.hasSession { stopSpoofing }
            }
            .padding(activeTrayInset)
            .modifier(ControlPanelStyle(cornerRadius: activeTrayRadius, active: true))
        } else if session.pinIsPreview, let pin = session.pin {
            simplePlaceCard(pin)
        } else if session.hasSession {
            // Only a real session gets a holding card. An idle error is shown by
            // the app-level alert, not as a fake location with a dead Stop.
            simpleHoldCard
        }
    }

    private var simplePreparedCard: some View {
        Group {
            if let prepared = planner.preparedRoute {
                VStack(alignment: .leading, spacing: 8) {
                    // The compact name opens the full details on tap, like the
                    // Advanced preview header.
                    Button { planner.editPreparedRoute() } label: {
                        Text(prepared.route.destination.name)
                            .font(.headline.weight(.semibold))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(prepared.route.destination.name)
                    .accessibilityHint("Opens the full route details")
                    .accessibilityIdentifier("route.preparedName")
                    Text("Preview · \(JourneyText.distance(prepared.route.track.length))")
                        .font(.caption).foregroundStyle(.secondary)
                    PreparedRouteControls(prepared: prepared, compact: true)
                    if session.hasSession { stopSpoofing }
                }
                .padding(activeTrayInset)
                .modifier(ControlPanelStyle(cornerRadius: activeTrayRadius, active: true))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("simple.routePreview")
            }
        }
    }

    private func simplePlaceCard(_ pin: CLLocationCoordinate2D) -> some View {
        let name = session.suggestedFavoriteName(for: pin)
        let coordinate = String(format: "%.5f, %.5f", pin.latitude, pin.longitude)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(name)
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .accessibilityLabel(name)
                    if preferences.mapInterface.showCoordinates {
                        Text(coordinate)
                            .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                            .accessibilityIdentifier("simple.coordinates")
                    }
                }
                Spacer(minLength: 0)
                Button { saveSimplePin(pin) } label: {
                    Image(systemName: session.savedPin(at: pin) == nil ? "bookmark" : "bookmark.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(ElsepinTheme.accent)
                .accessibilityLabel(session.savedPin(at: pin) == nil ? "Save pin" : "Edit pin")
                .accessibilityIdentifier("simple.save")
                Button {
                    planner.cancelPendingPreview()
                    session.clearPinPreview()
                } label: {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .semibold))
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss place")
                .accessibilityIdentifier("simple.dismiss")
            }
            layout {
                Button { routeFromSimpleSelection(pin, name: name) } label: {
                    Label("Route here", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, minHeight: 48)
                        .padding(.horizontal, 14).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(ElsepinTheme.accent)
                .disabled(session.isBusy)
                .accessibilityIdentifier("simple.route")
                Button {
                    planner.cancelPendingPreview()
                    session.teleport(to: pin, pairing: pairing)
                } label: {
                    Label("Teleport here", systemImage: "location.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
                }
                .buttonStyle(ElsepinActionStyle(immediatePress: true, compact: true, cornerRadius: 15))
                .disabled(session.isBusy)
                .accessibilityIdentifier("simple.teleport")
            }
            // A new preview can sit over a held location. Keep Stop in this card
            // instead of hiding it behind another tray.
            if session.hasSession { stopSpoofing }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 17)
        .modifier(ControlPanelStyle(cornerRadius: activeTrayRadius, active: true))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("simple.placeCard")
    }

    /// Route here uses the same planner and preview as every other entry.
    /// It never starts movement; Start route stays an explicit choice.
    private func routeFromSimpleSelection(_ pin: CLLocationCoordinate2D, name: String) {
        guard session.journey == nil, !session.isBusy else { return }
        let place = RoutePlace(name: name, coordinate: pin)
        session.pushNamedRecent(name: name, coordinate: pin)
        planner.previewPlan(to: place, session: session)
    }

    /// Save pin opens the same compact naming card as the map star. Save writes
    /// once; Cancel or a downward dismissal writes nothing.
    private func saveSimplePin(_ pin: CLLocationCoordinate2D) {
        let saved = session.savedPin(at: pin)
        let draft = PinDraft(place: saved, center: pin, selectedCoordinate: pin)
        draft.name = saved?.name ?? NameLimit.pin.suggestion(session.placeName(at: pin) ?? "")
        simplePinEditor = draft
    }

    /// Holding a location still shows an immediately available Stop.
    private var simpleHoldCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                traySymbol("location.fill")
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.isStopping ? "Stopping session" : "Holding location")
                        .font(.subheadline.weight(.semibold))
                    if let point = session.simulated {
                        Text(session.suggestedFavoriteName(for: point))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            if let error = session.lastError {
                Text(error).font(.caption).foregroundStyle(ElsepinTheme.statusWarn)
                    .fixedSize(horizontal: false, vertical: true)
            }
            stopSpoofing
        }
        .padding(activeTrayInset)
        .modifier(ControlPanelStyle(cornerRadius: activeTrayRadius, active: true))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("simple.holdingCard")
    }

    @ViewBuilder private var compactJourneyPanel: some View {
        if let route = session.activeRoute, let trip = session.journey {
            let status = RouteJourneyPresentation.subtitle(phase: session.effectivePhase, state: trip.state,
                restored: session.restoredRouteAwaitingConnection, recovering: session.recoveringRoute)
            let remaining = JourneyText.distance(trip.remainingMetres)
            VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 8 : 10) {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(status)
                            .font(.caption.weight(.semibold))
                            .accessibilityIdentifier("route.activeStatus")
                        Text(compactJourneyControls ? "\(remaining) left" : "\(remaining) remaining")
                            .font(compactJourneyControls ? .caption2 : .caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("\(remaining) remaining")
                            .accessibilityIdentifier("route.remainingDistance")
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                }
                // The summary and movement actions keep their space when details scroll.
                if routeDetailsCollapsed {
                    journeyDetails(route: route, trip: trip, status: status, remaining: remaining)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ViewThatFits(in: .vertical) {
                    journeyDetails(route: route, trip: trip, status: status, remaining: remaining)
                        .fixedSize(horizontal: false, vertical: true)
                    ScrollView {
                        journeyDetails(route: route, trip: trip, status: status, remaining: remaining)
                    }.scrollBounceBehavior(.basedOnSize)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("route.detailsScroll")
                    }
                }
                journeyActions(trip: trip).fixedSize(horizontal: false, vertical: true).layoutPriority(2)
            }
            .padding(.horizontal, activeTrayInset)
            .padding(.vertical, 14)
            .frame(maxHeight: availableHeight, alignment: .bottom)
            .fixedSize(horizontal: false, vertical: true)
            .modifier(ControlPanelStyle(cornerRadius: preferences.visualStyle == .bloom ? activeTrayRadius : nil, active: true))
            .shadow(color: .black.opacity(0.10), radius: 16, y: 6)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("route.controlTray")
        }
    }

    private func journeyDetails(route: PlannedRoute, trip: JourneyProgress, status: String, remaining: String) -> some View {
        // The destination stays visible while the route is active, even between
        // turn instructions. The compact label keeps one line and opens details.
        let simple = preferences.mapInterface.isSimple
        let summaryOnly = simple || routeDetailsCollapsed
        let showsDestination = session.journey != nil
        return VStack(alignment: .leading, spacing: 10) {
            let headerLayout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            headerLayout {
                if showsDestination || !typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 2 + (typeSize.isAccessibilitySize ? 0 : scale.extraTextSpacing)) {
                        if showsDestination {
                            // Compact name labels use one line and a tail ellipsis.
                            // Tapping opens the full details without a route command.
                            Button { planner.isPresented = true } label: {
                                Text(route.destination.name).elsepinTitle(.headline, fallbackWeight: .semibold)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!controlsEnabled || scenePhase != .active)
                            .accessibilityLabel(route.destination.name)
                            .accessibilityHint("Opens the full destination name and route details")
                            .accessibilityIdentifier("route.destinationName")
                        }
                        if !typeSize.isAccessibilitySize {
                            Text(status).font(showsDestination ? .caption : .subheadline.weight(.semibold))
                                .foregroundStyle(showsDestination ? .secondary : .primary)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                if !simple {
                    HStack(spacing: 8) {
                        Button {
                            // Presentation only: never change the map viewport or route commands.
                            withAnimation(session.lowPower ? nil : panelAnimation) { routeDetailsCollapsed.toggle() }
                        } label: {
                            Image(systemName: routeDetailsCollapsed ? "chevron.up" : "chevron.down")
                                .font(.system(size: 20, weight: .semibold))
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!controlsEnabled || scenePhase != .active)
                        .accessibilityLabel(routeDetailsCollapsed ? "Expand route details" : "Collapse route details")
                        .accessibilityValue(routeDetailsCollapsed ? "Collapsed" : "Expanded")
                        .accessibilityHint("Route progress, Pause or Resume, and Stop stay available.")
                        routeActionsMenu
                    }
                }
            }
            if !summaryOnly {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
                layout {
                    Button { showMovementSheet = true } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(preferences.speedUnit.formatted(mph: session.speedMPH(for: session.travelMode)))
                                .font(.title3.weight(.semibold)).monospacedDigit()
                            Label("Target speed", systemImage: session.travelMode.icon).font(.caption).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityHint("Adjust mode and speed")
                    if !typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(remaining).font(.title3.weight(.semibold)).monospacedDigit()
                            Text("Remaining").font(.caption).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            ProgressView(value: trip.fraction).tint(ElsepinTheme.accent).accessibilityLabel("Route progress")
            if summaryOnly && !typeSize.isAccessibilitySize {
                Text("\(remaining) remaining")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            if session.restoredRouteAwaitingConnection {
                Text(session.automaticRecoveryPending ? "Waiting for Wi-Fi to resume. Keep LocalDevVPN on." : "Paused · Resume when ready.")
                    .font(.caption).foregroundStyle(.secondary)
            } else if session.effectivePhase != .active {
                Text("Waiting for your iPhone to confirm the connection. Arrival time is unavailable.").font(.caption).foregroundStyle(ElsepinTheme.statusWarn)
            } else if trip.state == .arrived {
                Text("Your iPhone may keep the last simulated location. Tap Stop spoofing to clear it.").font(.caption).foregroundStyle(.secondary)
            } else if !summaryOnly, let seconds = session.journeyRemainingSeconds {
                Text("About \(JourneyText.duration(seconds)) including stops").font(.caption).foregroundStyle(.secondary)
            }
            if !summaryOnly, session.currentStop == nil, let next = route.stops.first(where: { $0.metres > trip.travelledMetres + 0.001 }) {
                Text("Next: \(next.name)").font(.caption).foregroundStyle(.secondary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
            }
            if let note = route.source.playbackNote(mode: session.travelMode) {
                Text(note).font(.caption).foregroundStyle(ElsepinTheme.statusWarn)
            }
            RouteExtrasControls()
            ArrivalControls()
            if session.routeRerouting {
                HStack { ProgressView("Finding route…"); Spacer(); Button("Cancel") { session.cancelReroute() }.frame(minHeight: 44) }.font(.caption)
            } else if session.routeJumping {
                ProgressView("Moving to selected point…").font(.caption)
            }
            if session.pinIsPreview, let point = session.pin {
                Text(session.suggestedFavoriteName(for: point)).font(.caption).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                teleportPin
            }
        }
    }

    private var routeActionsMenu: some View {
        Menu {
            Button("Mode & speed", systemImage: "speedometer") { showMovementSheet = true }
            Button("Route details", systemImage: "list.bullet") { planner.isPresented = true }
            if session.nextRoutePlan != nil {
                Button("Cancel next route", systemImage: "xmark.circle") { session.cancelNextRoute() }
            }
            Divider()
            Button("End route and hold location", systemImage: "stop.fill") { session.stopRoute() }
                .disabled(session.isBusy || session.routeStopping)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 20))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("Route controls and shortcuts")
        .accessibilityIdentifier("route.actions")
    }

    @ViewBuilder private var minimizedPanel: some View {
        let layout = preferences.mapInterface
        if let trip = session.journey, let route = session.activeRoute {
            if layout.shows(.details) || layout.shows(.progress) {
                VStack(alignment: .leading, spacing: 4) {
                    if layout.shows(.details) {
                        HStack {
                            Text(route.destination.name).font(.headline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            routeActionsMenu
                        }
                    }
                    if layout.shows(.progress) {
                        Text("\(JourneyText.distance(trip.remainingMetres)) remaining").font(.caption)
                        ProgressView(value: trip.fraction).tint(ElsepinTheme.accent)
                            .accessibilityLabel("Route progress")
                    }
                }.padding(10).modifier(ControlPanelStyle())
            }
            journeyActions(trip: trip)
        } else {
            if session.joystickActive {
                HStack {
                    Button { session.stopJoystick() } label: {
                        Label("Close joystick", systemImage: "gamecontroller")
                    }.buttonStyle(ElsepinActionStyle(kind: .secondary, compact: true))
                    Spacer()
                    JoystickPad(radius: 27, inputEnabled: joystickInputEnabled) { session.updateJoystick(vector: $0) }
                }
            }
            primaryActions
            if session.effectivePhase == .disconnected || session.effectivePhase == .unverified {
                SessionRetryButton().font(.caption.weight(.semibold))
            }
        }
        if layout.shows(.shortcuts), planner.preparedRoute == nil || session.joystickActive {
            let arrangement = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 4))
            arrangement { trayItems }.modifier(ControlPanelStyle())
        }
    }

    private func journeyActions(trip: JourneyProgress) -> some View {
        VStack(spacing: 8) {
            let actions = typeSize.isAccessibilitySize && !compactJourneyControls
                ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
            actions {
                if session.restoredRouteAwaitingConnection {
                    Button { showRecovery = true } label: {
                        recoveryActionLabel("Resume route", icon: "play.fill")
                    }
                    .buttonStyle(ElsepinActionStyle(immediatePress: true, cornerRadius: activeActionRadius)).frame(minHeight: 44)
                    .accessibilityLabel("Resume route")
                    Button { session.stopRoute() } label: {
                        recoveryActionLabel("Cancel recovery", icon: "xmark")
                    }
                    .buttonStyle(ElsepinActionStyle(kind: .secondary, immediatePress: true, cornerRadius: activeActionRadius)).frame(minHeight: 44)
                    .accessibilityLabel("Cancel recovery")
                }
                if session.routeActive && !session.routeStopping {
                    let title = trip.state == .pausing ? "Pausing…" : session.routePaused ? "Resume" : "Pause"
                    let icon = session.routePaused ? "play.fill" : "pause.fill"
                    Button { session.toggleRoutePause() } label: {
                        Group {
                            if compactJourneyControls {
                                compactJourneyActionTitle(title, icon: icon)
                            } else if typeSize.isAccessibilitySize {
                                Text(title)
                            } else {
                                Label(title, systemImage: icon)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(ElsepinActionStyle(immediatePress: true, cornerRadius: activeActionRadius))
                    .disabled(!session.canEditRouteMovement || trip.state == .pausing || (session.routePaused && session.effectivePhase != .active))
                    .accessibilityLabel(title)
                    .accessibilityIdentifier("session.pause")
                }
                if session.hasSession { stopSpoofing(cornerRadius: activeActionRadius) }
            }
            if session.routeStopping { ProgressView("Ending route…").font(.caption) }
            if session.effectivePhase == .disconnected || session.effectivePhase == .unverified {
                SessionRetryButton().font(.caption.weight(.semibold))
            }
        }
    }

    @ViewBuilder private func recoveryActionLabel(_ title: String, icon: String) -> some View {
        if compactJourneyControls {
            compactJourneyActionTitle(title, icon: icon)
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        } else {
            Text(title)
        }
    }

    private func compactJourneyActionTitle(_ title: String, icon: String) -> some View {
        ViewThatFits(in: .horizontal) {
            Text(title).font(.caption2.weight(.semibold)).fixedSize(horizontal: true, vertical: false)
            Image(systemName: icon).font(.system(size: 22, weight: .semibold)).accessibilityHidden(true)
        }
    }

    private var panelHandle: some View {
        Button { setCollapsed(!collapsed) } label: {
            Image(systemName: collapsed ? "chevron.up" : "chevron.down")
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!interactionsAvailable)
        .highPriorityGesture(
            DragGesture(minimumDistance: 12, coordinateSpace: .global)
                .updating($handleTouchActive) { _, active, _ in active = true }
                .onChanged { value in
                    guard interactionsAvailable else { interruptHandle(); return }
                    var transaction = Transaction(); transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        handleDrag.update(x: Double(value.translation.width), y: Double(value.translation.height))
                    }
                }
                .onEnded { value in
                    guard interactionsAvailable else { interruptHandle(); return }
                    withAnimation(panelAnimation) {
                        collapsed = handleDrag.finish(collapsed: collapsed, height: Double(detailHeight),
                                                      predictedY: Double(value.predictedEndTranslation.height))
                    }
                }
        )
        .accessibilityLabel(collapsed ? "Expand controls" : "Collapse controls")
        .accessibilityIdentifier("map.trayHandle")
    }

    private var previewAddress: (title: String, value: String?)? {
        guard session.journey == nil, planner.preparedRoute == nil, !session.joystickActive,
              session.pinIsPreview, let pin = session.pin, let address = session.selectedPinAddress else { return nil }
        let name = session.suggestedFavoriteName(for: pin)
        let addressIsTitle = address == name || session.selectedPinUsesAddressAsTitle
        let title = session.isStopping ? "Stopping session" : addressIsTitle ? address : name
        return (title, addressIsTitle ? nil : address)
    }

    private func previewAddressRow(title: String, address: String?) -> some View {
        ViewThatFits(in: .horizontal) {
            pinAddressText(title: title, address: address, wraps: false)
                .fixedSize(horizontal: true, vertical: false)
            pinAddressText(title: title, address: address, wraps: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pinAddressText(title: String, address: String?, wraps: Bool) -> some View {
        HStack(alignment: wraps ? .top : .center, spacing: 8) {
            traySymbol("mappin")
            VStack(alignment: .leading, spacing: wraps ? 6 : 2) {
                Text(title).font(.subheadline.weight(.semibold))
                    .lineSpacing(wraps && address == nil ? 2 : 0)
                if let address {
                    Text(address).font(.caption).foregroundStyle(.secondary)
                        .lineSpacing(wraps ? 2 : 0)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        // Keep the extra space with the address so it can scroll on short screens.
        .padding(.bottom, wraps ? (typeSize.isAccessibilitySize ? 12 : 10) : 0)
    }

    @ViewBuilder private var expandedDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            if session.journey != nil {
                JourneyCard(showsControls: false)
            } else if !session.joystickActive && !session.hasSession && !session.isStopping &&
                        !session.pinIsPreview && session.pin == nil && session.simulated == nil && session.lastError == nil {
                idleMapHeading
            } else if !session.joystickActive {
                HStack(alignment: .center, spacing: 8) {
                    traySymbol(session.pinIsPreview ? "mappin" : session.hasSession ? "location.fill" : "map")
                    VStack(alignment: .leading, spacing: 2 + (typeSize.isAccessibilitySize ? 0 : scale.extraTextSpacing)) {
                        Text(session.isStopping ? "Stopping session" : session.pinIsPreview ? session.pin.map { session.suggestedFavoriteName(for: $0) } ?? "Dropped pin" : session.isSpoofing ? "Holding location" : session.hasSession || session.lastError != nil ? session.statusTitle : "Where to next?")
                            .font(.subheadline.weight(.semibold))
                        if let point = session.pinIsPreview ? session.pin : session.simulated {
                            if !session.pinIsPreview || (preferences.mapInterface.showCoordinates && session.selectedPinAddress == nil) {
                                Text(session.pinIsPreview ? String(format: "%.5f, %.5f", point.latitude, point.longitude) : session.suggestedFavoriteName(for: point))
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                        } else {
                            Text("Search or draw a route.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            if session.joystickActive {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        RouteModeMenu()
                        speedButton
                    }
                    Spacer(minLength: 0)
                    Group {
                        if collapsed {
                            // Preserve the expandable height without leaving a
                            // second set of joystick accessibility controls mounted.
                            Color.clear.allowsHitTesting(false).accessibilityHidden(true)
                        } else {
                            JoystickPad(radius: 32, inputEnabled: joystickInputEnabled) { session.updateJoystick(vector: $0) }
                                .transition(.identity)
                        }
                    }
                    .frame(width: 96, height: 96)
                }
            } else if session.journey != nil {
                HStack(spacing: 8) {
                    RouteModeMenu()
                    Spacer(minLength: 0)
                    speedButton
                }
            }
        }
    }

    @ViewBuilder private var preparedHeader: some View {
        if let prepared = planner.preparedRoute {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Button { planner.editPreparedRoute() } label: {
                        Text(prepared.route.destination.name).font(.subheadline.weight(.semibold))
                            .lineLimit(1).truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(session.isBusy || session.routeActive)
                    .accessibilityLabel(prepared.route.destination.name)
                    .accessibilityHint("Opens the full destination name and route details")
                    .accessibilityIdentifier("route.preparedName")
                    Text(JourneyText.distance(prepared.route.track.length)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                preparedOptions
            }
        }
    }

    private var preparedOptions: some View {
        HStack(spacing: 2) {
            panelHandle
            Menu {
                Button("Edit route", systemImage: "slider.horizontal.3") { planner.editPreparedRoute() }
                    .disabled(session.isBusy || session.routeActive)
                Button("Joystick", systemImage: "gamecontroller") { activate(.joystick) }
                    .disabled(session.isBusy || session.routeActive)
            } label: {
                Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Route options")
        }
    }

    private var idleMapHeading: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Where to next?").elsepinTitle(.title3, fallbackWeight: .semibold)
                .accessibilityAddTraits(.isHeader)
            Text("Tap the map to drop a pin.").elsepinSupportingText(.caption)
        }
        .padding(.leading, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func traySymbol(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.subheadline.weight(.semibold))
            .foregroundStyle(ElsepinTheme.accent).frame(width: 32, height: 32)
            .background(ElsepinTheme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            .accessibilityHidden(true)
    }

    private var speedButton: some View {
        Button { showMovementSheet = true } label: {
            HStack(spacing: 7) {
                Text(preferences.speedUnit.formatted(mph: session.speedMPH(for: session.travelMode))).monospacedDigit()
                Image(systemName: "slider.horizontal.3").font(.caption)
            }.font(.subheadline.weight(.semibold)).frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Adjust movement speed")
    }

    @ViewBuilder private var primaryActions: some View {
        if session.recoveryAvailable {
            Button { showRecovery = true } label: {
                Label("Resume interrupted trip…", systemImage: "arrow.counterclockwise")
                    .frame(maxWidth: .infinity)
            }.buttonStyle(ElsepinActionStyle(kind: .secondary, immediatePress: true))
        }
        if session.journey == nil && planner.preparedRoute == nil && session.pin != nil && (session.pinIsPreview || !session.hasSession) {
            if session.hasSession {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
                layout { teleportPin; stopSpoofing }
            } else { teleportPin }
        }
        if session.journey != nil {
            if session.routeRerouting {
                HStack {
                    ProgressView("Finding route…")
                    Spacer()
                    Button("Cancel") { session.cancelReroute() }.frame(minHeight: 44)
                }.font(.caption)
            } else if session.routeJumping {
                ProgressView("Moving to selected point…").font(.caption)
            }
            RoutePlaybackControls(compact: true)
        } else if let prepared = planner.preparedRoute {
            PreparedRouteControls(prepared: prepared, compact: true)
        }
        if session.hasSession && !(session.journey == nil && planner.preparedRoute == nil && session.pin != nil && session.pinIsPreview) { stopSpoofing }
    }

    @ViewBuilder private var trayItems: some View {
        ForEach(preferences.panelShortcuts) { item in
            trayItem(shortcutTitle(item), icon: shortcutIcon(item), selected: (item == .joystick && session.joystickActive)) { activate(item) }
        }
    }

    private func shortcutTitle(_ item: PanelShortcut) -> String {
        return item == .pause ? (session.routePaused ? "Continue" : "Pause") : item.title
    }
    private func shortcutIcon(_ item: PanelShortcut) -> String {
        item == .pause && session.routePaused ? "play.fill" : item.icon
    }
    private func activate(_ item: PanelShortcut) {
        switch item {
        case .batterySaver, .settings, .saved: break // Legacy shortcuts are removed during normalization.
        case .joystick:
            if session.joystickActive { session.stopJoystick() }
            else if let message = session.startJoystick(pairing: pairing) { showNotice(message) }
        case .speed:
            if session.joystickActive || session.journey != nil { showMovementSheet = true }
            else { showNotice("Start a route or open the joystick to adjust speed.") }
        case .pause:
            if session.routeActive { session.toggleRoutePause() }
            else { showNotice("No moving route to pause.") }
        }
    }

    private var teleportPin: some View {
        Button {
            if let pin = session.pin { session.teleport(to: pin, pairing: pairing) }
        } label: {
            Label("Teleport", systemImage: "location.fill")
                .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(ElsepinActionStyle(immediatePress: true, compact: true))
        .disabled(session.pin == nil || session.isBusy)
    }

    private var stopSpoofing: some View {
        stopSpoofing(cornerRadius: nil)
    }

    private var compactStopTitle: String {
        if session.isStopping { return "Stopping…" }
        return SessionLifetime.shared.stopPending ? "Clear" : "Stop"
    }

    private func stopSpoofing(cornerRadius: CGFloat?) -> some View {
        StopSpoofingButton(isVisible: controlsEnabled) {
            Group {
                if cornerRadius != nil && compactJourneyControls && !session.isStopping {
                    compactJourneyActionTitle(compactStopTitle, icon: session.recoveringRoute ? "xmark" : "stop.circle.fill")
                } else {
                    HStack(spacing: 4) {
                        if session.isStopping { ProgressView().controlSize(.small) }
                        else if !typeSize.isAccessibilitySize {
                            Image(systemName: "stop.circle")
                        }
                        Text(compactStopTitle)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(ElsepinActionStyle(kind: .destructive, immediatePress: true,
            compact: true, cornerRadius: cornerRadius, horizontalPadding: 8))
        .disabled(session.isStopping)
        .accessibilityLabel(session.stopButtonTitle)
        .accessibilityIdentifier("session.stop")
    }

    private var panelAnimation: Animation? {
        reduceMotion ? nil : .smooth(duration: 0.32)
    }

    private func setCollapsed(_ value: Bool) {
        guard interactionsAvailable else { return }
        withAnimation(panelAnimation) {
            handleDrag.interrupt(gestureActive: handleTouchActive)
            collapsed = value
        }
    }

    private func interruptHandle() {
        var transaction = Transaction(); transaction.disablesAnimations = true
        withTransaction(transaction) { handleDrag.interrupt(gestureActive: handleTouchActive) }
    }
    private func trayItem(_ title: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.subheadline.weight(.medium))
                Text(title).font(.caption.weight(.medium))
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(selected ? ElsepinTheme.accent : .secondary).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

private struct PreparedRouteControls: View {
    @EnvironmentObject private var library: TripLibrary
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var planner: RoutePlanner
    let prepared: PreparedRoute
    var compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !compact {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(prepared.route.destination.name).font(.headline).lineLimit(1)
                        Text("Preview · \(prepared.route.travelSections.isEmpty ? prepared.mode.title : "Section settings") · \(JourneyText.distance(prepared.route.track.length))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Button { planner.editPreparedRoute() } label: {
                        Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Edit route preview")
                }
            }
            HStack(spacing: 10) {
                Button {
                    var linked = prepared
                    if linked.editingTripID == nil, let id = linked.historyID, library.trips.contains(where: { $0.id == id }) {
                        linked.editingTripID = id
                    }
                    session.startPreparedRoute(linked, pairing: pairing) { [weak planner = planner, routeID = prepared.id] in
                        planner?.discardPreparedRoute(ifMatching: routeID)
                    }
                } label: {
                    Label("Start route", systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ElsepinActionStyle(immediatePress: true, compact: compact))
                .disabled(session.isBusy || session.routeActive || session.status == .stopping)
                Button { planner.discardPreparedRoute() } label: {
                    Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Discard route preview")
                    .disabled(session.isBusy || session.routeActive)
            }
            if let note = prepared.continuationNote {
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct ControlPanelStyle: ViewModifier {
    @Environment(\.elsepinVisualStyle) private var style
    var cornerRadius: CGFloat? = nil
    var active = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius ?? style.cornerRadius + 6, style: .continuous)
        content.elsepinGlass(active ? .mapControl : .regular, in: shape)
    }
}

extension SessionPhase {
    var color: Color {
        switch self {
        case .active: return ElsepinTheme.accent
        case .disconnected: return ElsepinTheme.statusBad
        case .connecting, .reconnecting, .stopping, .unverified: return .orange
        case .idle: return .secondary
        }
    }
}
