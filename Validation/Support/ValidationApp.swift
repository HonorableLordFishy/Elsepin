#if !ELSEPIN_UI_TESTING || !targetEnvironment(simulator)
#error("Validation fixtures must never compile into a device app")
#endif
import Combine
import CoreFoundation
import SwiftUI
import MapKit
import Network
import UIKit

@MainActor
enum ValidationSpeedSliderTrace {
    struct Sample: Encodable {
        let phase: String
        let thumb: Double
        let requested: Double
        let binding: Double
    }

    static let enabled = ProcessInfo.processInfo.arguments.contains("--speed-slider-trace")
    private static var samples: [Sample] = []

    static func record(phase: String, thumb: Double, requested: Double, binding: Double) {
        guard enabled, samples.count < 512 else { return }
        samples.append(Sample(phase: phase, thumb: thumb, requested: requested, binding: binding))
    }

    static func drain() -> String {
        defer { samples.removeAll(keepingCapacity: true) }
        guard let data = try? JSONEncoder().encode(samples) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }
}

enum ValidationFixture {
    static let enabled = ProcessInfo.processInfo.arguments.contains("--elsepin-ui-test")
    static var scenario: String { ProcessInfo.processInfo.environment["ELSEPIN_TEST_SCENARIO"] ?? "idle" }
    static var largeText: Bool { ProcessInfo.processInfo.arguments.contains("--large-text") }
    static var dark: Bool { ProcessInfo.processInfo.arguments.contains("--dark") }
    static var fallback: Bool { ProcessInfo.processInfo.arguments.contains("--accessibility-fallback") }
    static var routeIdentityScenario: Bool { scenario.hasPrefix("route-identity-") }
    static var nativeGPXRoundTrip: Bool { scenario == "home-solid-gpx-round-trip" }
    static var directWiFiTest: Bool {
        ["direct-wifi-accepted", "direct-wifi-unavailable",
         "direct-wifi-no-reply", "direct-wifi-pairing-rejected"].contains(scenario)
    }
    static var nativeGPXFiles: ValidationNativeGPX.FileSet? {
        switch scenario {
        case "home-solid-gpx-sizes": .sizes
        case "home-solid-gpx-malformed": .malformed
        case "home-solid-gpx-generic-data": .genericData
        default: nil
        }
    }
    static var joystickViewport: Bool {
        scenario == "held-location" && ProcessInfo.processInfo.arguments.contains("--joystick-viewport")
    }
    static var firstLaunch: Bool { scenario == "first-launch" }
    static var drawnRoute: Bool { scenario == "drawn-route" }
    static var routeReconnect: Bool { scenario == "route-reconnect" }
    static var routePace: Bool { scenario == "route-pace" || routePaceSteady || routePaceDwell }
    static var routePaceSteady: Bool { scenario == "route-pace-steady" }
    static var routePaceDwell: Bool { scenario == "route-pace-dwell" }
    static var routeSeekResult: String? { ProcessInfo.processInfo.environment["ELSEPIN_TEST_SEEK_RESULT"] }
    static var tightTurns: Bool { scenario == "route-tight-turns" }
    static var tightTurnSpeed: Double {
        let configured = ProcessInfo.processInfo.environment["ELSEPIN_TEST_TIGHT_TURN_MPH"].flatMap(Double.init)
        return configured.flatMap { [25.0, 85, 185, 200].contains($0) ? $0 : nil } ?? 200
    }
    static var tightTurnZoom: Double {
        ProcessInfo.processInfo.environment["ELSEPIN_TEST_TIGHT_TURN_CAMERA"] == "wide" ? 5000 : 300
    }
    static var tightTurnFollow: Bool { !ProcessInfo.processInfo.arguments.contains("--fixed-camera") }
    static var mapZoomWorkload: String? {
        let prefix = "home-map-zoom-"
        guard scenario.hasPrefix(prefix) else { return nil }
        return String(scenario.dropFirst(prefix.count))
    }
    static var mapZoomCenter: CLLocationCoordinate2D {
        switch mapZoomWorkload {
        case "pins": CLLocationCoordinate2D(latitude: 45.523, longitude: -122.676)
        case "route": CLLocationCoordinate2D(latitude: 39.742, longitude: -104.991)
        default: CLLocationCoordinate2D(latitude: 42.331, longitude: -83.046)
        }
    }
    static func mapZoomRoute() -> PlannedRoute {
        let center = mapZoomCenter
        let coordinates = (0..<80_000).map { index in
            CLLocationCoordinate2D(latitude: center.latitude + 0.046 + sin(Double(index) / 140) * 0.001,
                                   longitude: center.longitude - 0.04 + Double(index) * 0.000001)
        }
        let track = RouteTrack(coordinates.map { RoutePoint($0) })!
        return PlannedRoute(name: "Synthetic 80,000-point route",
            origin: RoutePlace(name: "Fixture start", coordinate: coordinates[0]),
            destination: RoutePlace(name: "Fixture end", coordinate: coordinates[coordinates.count - 1]),
            coordinates: coordinates, track: track, source: .drawn, distance: track.length,
            notices: [], appleTravelTime: nil, instructions: [], calculatedAt: Date())
    }
    static var stopNetworkPath: StopNetworkPath? {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--stop-cellular") {
            return StopNetworkPath(status: .satisfied, usesCellular: true, usesWiFi: false, usesEthernet: false)
        }
        if arguments.contains("--stop-wifi") {
            return StopNetworkPath(status: .satisfied, usesCellular: false, usesWiFi: true, usesEthernet: false)
        }
        return nil
    }
    static let reconnectTripName = "Test park loop"
    static let paceTripName = "Test straight drive"
    static let routeReplacementRequest = Notification.Name("com.n3mostudio.elsepin.validation.replace-route")
    static let unreadableTrips = Data("corrupt disposable trips".utf8)
    static let longName = "Test botanical garden walking route beside the riverside observatory and community orchard"
    static let updatedPinAddress = "12 Main Street, New York, NY 10019"
    static let shortPinLayoutAddress = "12 Oak Street"
    static let longPinLayoutAddress = "1842 North Observatory Promenade, Riverside Botanical Garden, West Conservatory Entrance, Lower Hudson River Waterfront, New York, NY 10019"
    static let addressOnlyPinLayoutPoint = CLLocationCoordinate2D(latitude: 40.761, longitude: -73.990)
    static let addressOnlyPinLayoutAddress = "940 North Observatory Promenade, Riverside Botanical Garden, Lower Hudson Waterfront, Reservoir Service Trail, North Arboretum Conservatory, Garden Education Annex, North River Research Campus, Manhattan Waterfront District, New York, NY 10019, Wren Gate"
    static let points = [CLLocationCoordinate2D(latitude: 40.768, longitude: -73.981),
                         CLLocationCoordinate2D(latitude: 40.770, longitude: -73.975),
                         CLLocationCoordinate2D(latitude: 40.779, longitude: -73.970)]
    static let searchCorridorPoints = [-73.981, -73.791, -73.601].map {
        CLLocationCoordinate2D(latitude: 40.770, longitude: $0)
    }
    static var route: PlannedRoute {
        if tightTurns {
            let locations = [
                CLLocationCoordinate2D(latitude: 40.77, longitude: -73.981),
                CLLocationCoordinate2D(latitude: 40.77, longitude: -73.980855),
                CLLocationCoordinate2D(latitude: 40.77015, longitude: -73.980855),
                CLLocationCoordinate2D(latitude: 40.77015, longitude: -73.955)
            ]
            return makeRoute(locations, start: "Tight turns start", end: "Tight turns destination")
        }
        if scenario == "route-search-coverage" {
            return makeRoute(searchCorridorPoints, start: "Test search start", end: "Test search destination")
        }
        if scenario == "route-directions-step" || scenario == "route-directions-demo" {
            let firstLeg = RoutePoint(points[0]).distance(to: RoutePoint(points[1]))
            let end = firstLeg + RoutePoint(points[1]).distance(to: RoutePoint(points[2]))
            let demo = scenario == "route-directions-demo"
            var route = makeRoute(points, start: demo ? "Riverside Park" : "Test garden entrance",
                             end: demo ? "Hudson Greenway" : longName,
                             source: .apple(.walking), instructions: [
                                RouteInstruction(id: 0, text: "Turn left onto Riverside Walk", endDistance: firstLeg,
                                    isTurnByTurn: true, maneuver: .init(metres: 0, point: RoutePoint(points[0]))),
                                RouteInstruction(id: 1, text: "Turn right onto Observatory Path", endDistance: end,
                                    isTurnByTurn: true, maneuver: .init(metres: firstLeg, point: RoutePoint(points[1]))),
                                RouteInstruction(id: 2, text: "Arrive at the orchard", endDistance: end,
                                    isTurnByTurn: true, maneuver: .init(metres: end, point: RoutePoint(points[2])))
                             ])
            if demo { route.name = "Riverside Walk" }
            return route
        }
        return makeRoute(points, start: "Test garden entrance", end: longName)
    }
    static var replacementRoute: PlannedRoute {
        makeRoute(Array(points.reversed()), start: longName, end: "Test replacement destination")
    }
    private static func makeRoute(_ points: [CLLocationCoordinate2D], start: String, end: String,
                                  source: RoutePathSource = .drawn, instructions: [RouteInstruction] = []) -> PlannedRoute {
        let track = RouteTrack(points.map { RoutePoint($0) })!
        return PlannedRoute(name: end,
            origin: RoutePlace(name: start, coordinate: points[0]),
            destination: RoutePlace(name: end, coordinate: points[points.count - 1]),
            coordinates: points, track: track, source: source, distance: track.length,
            notices: ["Synthetic test path only. These are not verified walking directions."],
            appleTravelTime: nil, instructions: instructions, calculatedAt: Date())
    }
    @MainActor static func prepare() {
        guard enabled, Bundle.main.bundleIdentifier == "com.n3mostudio.elsepin.validation" else {
            preconditionFailure("Disposable validation app must be launched explicitly by UI tests")
        }
        if ProcessInfo.processInfo.arguments.contains("--reset-welcome-installation-lock") {
            do { try WelcomeUseRestriction.resetForValidation() }
            catch { preconditionFailure("Could not reset the disposable welcome lock: \(error)") }
        }
        guard !WelcomeUseRestriction.hasPersistedLock else { return }
        // Only the isolated performance fixture may preserve its seeded sandbox.
        // This avoids counting synthetic data creation as app launch work.
        if scenario == "home-professional-demo",
           ProcessInfo.processInfo.arguments.contains("--preserve-performance-fixture") { return }
        if scenario == "route-search-replacement" {
            // The test runner requests the transition while the native dialog is on screen.
            CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
                Task { @MainActor in
                    NotificationCenter.default.post(name: ValidationFixture.routeReplacementRequest, object: nil)
                }
            }, routeReplacementRequest.rawValue as CFString, nil, .deliverImmediately)
        }
        if scenario == "backup-settings", ProcessInfo.processInfo.arguments.contains("--preserve-backup-test-data") { return }
        if let files = nativeGPXFiles {
            if ProcessInfo.processInfo.arguments.contains("--preserve-gpx-test-data") { return }
            do { try ValidationNativeGPX.prepare(files) }
            catch { preconditionFailure("Could not seed disposable Files GPX: \(error)") }
        }
        if firstLaunch || drawnRoute || scenario == "hold-relaunch", ProcessInfo.processInfo.arguments.contains("--preserve-everyday-test-data") { return }
        // The validation bundle has its own sandbox and no App Group entitlement.
        // Each launch resets fixture data, except when a relaunch checks a saved preference.
        if scenario == "backup-settings" {
            let manager = FileManager.default
            let observation = ValidationBackupHarness.observedExportURL
            if manager.fileExists(atPath: observation.path) {
                do { try manager.removeItem(at: observation) }
                catch { preconditionFailure("Could not clear the old export observation: \(error)") }
            }
            do { try ValidationBackupHarness.prepareMalformedBackup() }
            catch { preconditionFailure("Could not stage malformed backup: \(error)") }
        }
        let defaults = UserDefaults.standard
        let domain = Bundle.main.bundleIdentifier!
        let preserveMapInterface = scenario == "home-solid-pin-layout"
            && ProcessInfo.processInfo.arguments.contains("--preserve-map-interface")
        let savedMapInterface = preserveMapInterface ? defaults.data(forKey: MapInterfacePreferences.defaultsKey) : nil
        if scenario == "home-professional-demo", ProcessInfo.processInfo.arguments.contains("--preserve-interface-scale") {
            if let keys = defaults.persistentDomain(forName: domain)?.keys {
                for key in keys where key != InterfaceScale.defaultsKey {
                    defaults.removeObject(forKey: key)
                }
            }
        } else {
            defaults.removePersistentDomain(forName: domain)
        }
        if let savedMapInterface { defaults.set(savedMapInterface, forKey: MapInterfacePreferences.defaultsKey) }
        if scenario.hasPrefix("home-solid") { defaults.set(false, forKey: "locus.glassPanel") }
        if joystickViewport { defaults.set([TravelMode.drive.rawValue: 200.0], forKey: UsualSpeedRules.preferenceKey) }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.removeItem(at: support.appendingPathComponent("Locus"))
        try? FileManager.default.removeItem(at: support.appendingPathComponent("SessionState/location-may-remain"))
        UserDefaults.standard.set(false, forKey: "locus.liveActivities")
        UserDefaults.standard.set(false, forKey: "locus.connectionAlerts")
        if mapZoomWorkload == "pins" {
            let center = mapZoomCenter
            // Put all 18 columns and 10 rows in the wide portrait viewport.
            // Offset them north so their symbols stay out of the sampled center crop.
            let pins = (0..<180).map { index in
                SavedPlace(name: "Fixture pin \(index)",
                    latitude: center.latitude + 0.022 + Double(index / 18) * 0.00065,
                    longitude: center.longitude + (Double(index % 18) - 8.5) * 0.002)
            }
            SavedPlace.save(pins, key: "locus.favorites")
            UserDefaults.standard.set(SavedPinVisibility.rangeMiles.upperBound, forKey: "locus.mapPinVisibilityMiles")
        }
        // Zoom workloads use only their own disposable fixtures. The generic
        // map demo seed would put a pin on the empty map and replace all 180
        // benchmark pins. The active route is started after the host appears.
        if mapZoomWorkload != nil { return }
        if scenario == "deleted-selection" {
            for index in (1...40).reversed() {
                _ = RecentlyDeletedStore.shared.keep(.place(BackupPlace(name: String(format: "Test deleted pin %02d", index),
                    latitude: points[1].latitude, longitude: points[1].longitude)))
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--retained-library-item") {
            // Restoring a pin requires a coordinate that the saved fixtures do not occupy.
            let deletedPoint = points[2]
            guard RecentlyDeletedStore.shared.keep(.place(BackupPlace(name: "Old pin",
                latitude: deletedPoint.latitude, longitude: deletedPoint.longitude))) != nil else {
                preconditionFailure("Could not seed a deleted place for the Library navigation journey")
            }
        }
        if nativeGPXRoundTrip {
            do { guard try ValidationNativeGPX.seedRoundTrip() else { preconditionFailure("Could not save disposable GPX export route") } }
            catch { preconditionFailure("Could not seed disposable GPX export route: \(error)") }
        } else if routeReconnect {
            guard TripLibrary().save(route: route, name: reconnectTripName, mode: .walk,
                                     speed: 1.4, smooth: false, favorite: true) else {
                preconditionFailure("Could not seed the disposable reconnect route")
            }
        } else if routePace {
            // Give the steady fixture time for the 23-second pace window
            // and native Pause/Resume interactions before arrival.
            let steadyLatitudes = routePaceSteady ? [40.770, 40.815, 40.860] : [40.770, 40.785, 40.800]
            let pacePoints = routePaceDwell ? [
                CLLocationCoordinate2D(latitude: 40.7700, longitude: -73.981),
                CLLocationCoordinate2D(latitude: 40.7705, longitude: -73.981),
                CLLocationCoordinate2D(latitude: 40.7705, longitude: -73.9802)
            ] : steadyLatitudes.map {
                CLLocationCoordinate2D(latitude: $0, longitude: -73.981)
            }
            var paceRoute = makeRoute(pacePoints, start: "Test drive start", end: "Test drive destination")
            if routePaceDwell {
                paceRoute.stops = [RouteStop(name: "Test four-second stop",
                    metres: paceRoute.track.cumulative[1], waitSeconds: 4)]
            }
            guard TripLibrary().save(route: paceRoute, name: paceTripName, mode: .drive,
                                     speed: 200, smooth: false, favorite: true) else {
                preconditionFailure("Could not seed the disposable pace route")
            }
        } else if ["home-professional-demo", "home-library-loading", "home-native-library"].contains(scenario) {
            let testsFolders = scenario == "home-native-library"
            SavedPlace.save([
                SavedPlace(name: "Riverside Park", latitude: points[0].latitude, longitude: points[0].longitude,
                           icon: SavedPlaceSymbol.star.rawValue, color: "mint", favorite: true),
                SavedPlace(name: "Hudson Greenway", latitude: points[1].latitude, longitude: points[1].longitude,
                           folder: testsFolders ? "Weekend" : nil, favorite: true)
            ], key: "locus.favorites")
            let loop = makeRoute(points, start: "Riverside Park", end: "Hudson Greenway")
            let library = TripLibrary()
            guard library.save(route: loop, name: "Riverside walk", mode: .walk,
                               speed: 1.4, smooth: false, favorite: true) else {
                preconditionFailure("Could not seed the disposable gallery route")
            }
            if testsFolders {
                guard let saved = library.trips.first else {
                    preconditionFailure("Could not read the saved route for the Library journey")
                }
                var deletedTrip = saved
                deletedTrip.id = UUID()
                deletedTrip.name = "Old route"
                let deletedArea = NamedArea(name: "Old area", points: points.map { RoutePoint($0) })
                guard RecentlyDeletedStore.shared.keep(.trip(deletedTrip)) != nil,
                      RecentlyDeletedStore.shared.keep(.area(deletedArea)) != nil else {
                    preconditionFailure("Could not seed deleted routes and areas for the Library journey")
                }
            }
            if scenario == "home-library-loading" {
                guard let saved = TripLibrary().trips.first else {
                    preconditionFailure("The deferred fixture requires its saved route")
                }
                UserDefaults.standard.set([saved.id.uuidString], forKey: "locus.widget.selected")
                UserDefaults.standard.set(saved.id.uuidString, forKey: "locus.widget.primary")
            }
        } else if scenario != "empty" && !firstLaunch && !drawnRoute {
            SavedPlace.save([SavedPlace(name: longName, latitude: points[1].latitude,
                longitude: points[1].longitude, favorite: true)], key: "locus.favorites")
            _ = TripLibrary().save(route: route, name: longName, mode: .walk,
                speed: 1.4, smooth: false, favorite: true)
        }
        if scenario == "pin-address-refresh" {
            SavedPlace.save([
                SavedPlace(name: "Neighboring pin", latitude: points[0].latitude + 0.00001, longitude: points[0].longitude,
                           address: "Neighbor's address"),
                SavedPlace(name: "My saved destination", latitude: points[0].latitude, longitude: points[0].longitude,
                           folder: "Trips", icon: SavedPlaceSymbol.star.rawValue, color: "mint", favorite: true, address: "Outdated address")
            ], key: "locus.favorites")
        }
        if scenario == "import-review" { AppDataWorkspace.defaults.set(Data("corrupt disposable pins".utf8),forKey:"locus.favorites") }
        if scenario == "import-review", ProcessInfo.processInfo.arguments.contains("--validated-recovery") {
            let current = SavedPlace(name: "Current saved place", latitude: 41, longitude: -72)
            let invalid = SavedPlace(name: "Duplicate saved place", latitude: 42, longitude: -72)
            let valid = SavedPlace(name: "Validated recovery place", latitude: 43, longitude: -72)
            do {
                let defaults = AppDataWorkspace.defaults
                let encoder = JSONEncoder()
                defaults.set(try encoder.encode([current]), forKey: "locus.favorites")
                defaults.set(try encoder.encode([invalid, invalid]), forKey: "locus.favorites.recovery")
                defaults.set(try encoder.encode([encoder.encode([valid])]), forKey: "locus.favorites.recovery.history")
            } catch { preconditionFailure("Could not seed recovery fixtures: \(error)") }
        }
        if scenario == "backup-unreadable-trips" {
            do { try unreadableTrips.write(to: AppDataWorkspace.file("Trips.json")) }
            catch { preconditionFailure("Could not seed unreadable trips: \(error)") }
        }
        if scenario == "home-solid-backup" {
            let backup = LibraryBackup(places: [
                BackupPlace(name: "Incoming duplicate pin", latitude: points[1].latitude, longitude: points[1].longitude),
                BackupPlace(name: "New backup pin", latitude: points[2].latitude, longitude: points[2].longitude)
            ], trips: [], preferences: nil).selecting([.places])
            do { UIPasteboard.general.string = try String(decoding: backup.encoded(), as: UTF8.self) }
            catch { preconditionFailure("Could not encode disposable clipboard backup: \(error)") }
        }
        if routeIdentityScenario {
            let library = TripLibrary()
            guard let saved = library.trips.first else { preconditionFailure("Missing disposable route") }
            library.move(saved, folder: "Route QA")
            if scenario == "route-identity-full" {
                let fillers = (1...49).map { index in
                    var trip = saved
                    trip.id = UUID(); trip.name = "Untouched route \(index)"
                    trip.favorite = index.isMultiple(of: 2); trip.folder = "Other routes"
                    return trip
                }
                do { guard try library.merge(fillers) else { preconditionFailure("Could not seed routes") } }
                catch { preconditionFailure("Invalid disposable routes: \(error)") }
            }
        }
    }
}

@main struct ValidationApp: App {
    @StateObject private var useRestriction = WelcomeUseRestriction()

    init() { ValidationFixture.prepare() }
    var body: some Scene {
        WindowGroup {
            if useRestriction.isLocked { WelcomeUseLockedView(restriction: useRestriction) }
            else if ValidationFixture.scenario == "system-live-activity" { ValidationLiveActivityHarness() }
            else if ValidationFixture.scenario == "geometry-latency" { ValidationGeometryHarness() }
            else { ValidationHost().environmentObject(useRestriction) }
        }
    }
}

private struct ValidationHost: View {
    @StateObject private var session = SpoofSession()
    @StateObject private var pairing = PairingStore()
    @StateObject private var preferences = SessionPreferences.shared
    @StateObject private var privacy = AppPrivacyController()
    @StateObject private var updates = AppUpdateController()
    @StateObject private var reset = AppResetController()
    @StateObject private var library = TripLibrary()
    @State private var opensMapAfterWelcome = false
    @AppStorage(SetupGate.defaultsKey) private var setupComplete = false
    @AppStorage(SetupGate.deferredKey) private var setupDeferred = false
    @State private var shortcut: ElsepinShortcut?
    @State private var details = false
    @State private var showSearch = false
    @State private var searchProviderCount = 0
    @State private var started = false
    @State private var runSession = false
    @State private var routeIndexBackend = "pending"
    @State private var permissionsReady = false
    @State private var routeLibrarySnapshot = ""
    @State private var routePlaybackTrace = "[]"
    @State private var speedSliderTrace = "[]"
    @State private var routeTurnPages: [String] = []
    @State private var routeDwellTrace = "null"
    @State private var nativeGPXDiskReport = ""
    @State private var pinAddressReport = ""
    @State private var stalePinDraft: PinDraft?

    private func checkSavedAddressRefresh() {
        let coordinate = ValidationFixture.points[0]
        let address = ValidationFixture.updatedPinAddress
        let saved = SavedPlace.load(key: "locus.favorites")
        let recents = SavedPlace.load(key: "locus.recents")
        let expected = SavedPlace(name: "My saved destination", latitude: coordinate.latitude, longitude: coordinate.longitude,
                                  folder: "Trips", icon: SavedPlaceSymbol.star.rawValue, color: "mint", favorite: true, address: address)
        guard session.previewSpotName == nil else { pinAddressReport = "The previous explicit label was retained"; return }
        guard saved.count == 2, saved.contains(expected) else { pinAddressReport = "Saved pin metadata changed"; return }
        guard saved.first(where: { $0.id != expected.id })?.address == "Neighbor's address" else {
            pinAddressReport = "Nearby pin address changed"; return
        }
        guard recents.first?.id == expected.id, recents.first?.address == address else { pinAddressReport = "Recent address is stale"; return }
        pinAddressReport = "Saved and recent addresses refreshed"
    }
    private var sessionScenario: Bool {
        ValidationFixture.routeIdentityScenario
            || ["moving", "paused", "connecting", "failed", "map-pins", "route-search-replacement",
                "route-search-coverage", "route-camera", "route-directions-step", "route-directions-demo",
                "route-tight-turns"].contains(ValidationFixture.scenario)
    }

    private var showsWelcome: Bool { ValidationFixture.firstLaunch && !setupComplete && !setupDeferred }

    private var colorScheme: ColorScheme? {
        if ValidationFixture.firstLaunch { return showsWelcome ? .dark : preferences.colorScheme }
        return ValidationFixture.dark ? .dark : .light
    }

    private func replaceRoute() async {
        guard session.routeActive else { return }
        session.stopRoute()
        if session.journey != nil {
            // Let the production worker settle any pending location write.
            for await journey in session.$journey.values where journey == nil { break }
        }
        guard !Task.isCancelled else { return }
        session.followRoute(ValidationFixture.replacementRoute, pairing: pairing, smoothing: false)
    }

    var body: some View {
        Group {
            if ValidationFixture.scenario == "reset-review" { NavigationStack { List { AppResetSection() } } }
            else if ValidationFixture.scenario == "home-appearance-accessibility" { NavigationStack { AppearanceSettingsView() } }
            else if ValidationFixture.scenario == "joystick-presets" { ValidationJoystickPresets() }
            else if ["route-editing", "route-editing-mixed"].contains(ValidationFixture.scenario) { ValidationRouteHarness() }
            else if ValidationFixture.scenario == "import-review" { ValidationImportHarness() }
            else if ValidationFixture.scenario.hasPrefix("backup-") { ValidationBackupHarness() }
            else if ValidationFixture.scenario == "deleted-selection" { NavigationStack { RecentlyDeletedView() } }
            else if showsWelcome {
                FirstRunView { opensMapAfterWelcome = true }
            }
            else if ValidationFixture.scenario == "home-library-loading" {
                ValidationDeferredLibraryRoot(incomingShortcut: $shortcut, incomingSessionDetails: $details)
            }
            else { RootView(incomingShortcut: $shortcut, incomingSessionDetails: $details, opensMapAfterWelcome: $opensMapAfterWelcome) }
        }
            .modifier(AppearancePresentation())
            .frame(maxWidth: ProcessInfo.processInfo.arguments.contains("--narrow") ? 320 : .infinity)
            .overlay(alignment: .top) {
                let overlay = VStack(spacing: 0) {
                Text("SIMULATOR TEST DATA")
                    .accessibilityIdentifier("validation.banner")
                    .accessibilityValue(routeIndexBackend)
                if ValidationFixture.routeIdentityScenario {
                    Button("Read route library") {
                        let reloaded = TripLibrary()
                        if let error = reloaded.error { routeLibrarySnapshot = "Library reload failed: \(error)" }
                        else if let data = try? JSONEncoder().encode(reloaded.trips) {
                            routeLibrarySnapshot = String(decoding: data, as: UTF8.self)
                        }
                    }.accessibilityIdentifier("validation.readRouteLibrary")
                    Text(routeLibrarySnapshot).lineLimit(1)
                        .accessibilityIdentifier("validation.routeLibrarySnapshot")
                }
                if ValidationSpeedSliderTrace.enabled {
                    Button {
                        speedSliderTrace = ValidationSpeedSliderTrace.drain()
                    } label: {
                        Text("Read speed slider trace").frame(minHeight: 44).contentShape(Rectangle())
                    }.accessibilityIdentifier("validation.readSpeedSliderTrace")
                    Text("Speed slider samples")
                        .accessibilityLabel(speedSliderTrace)
                        .accessibilityIdentifier("validation.speedSliderTrace")
                }
                if ValidationFixture.routePace || ValidationFixture.tightTurns {
                    Button {
                        routePlaybackTrace = LocationEngine.playbackTrace()
                        if ValidationFixture.routePaceDwell { routeDwellTrace = LocationEngine.dwellDepartureTrace() }
                    } label: {
                        Text("Read playback trace").frame(minHeight: 44).contentShape(Rectangle())
                    }.accessibilityIdentifier("validation.readPlaybackTrace")
                    Text("Adapter confirmations")
                        .accessibilityLabel(routePlaybackTrace)
                        .accessibilityIdentifier("validation.playbackTrace")
                    if ValidationFixture.routePaceDwell {
                        Text("Dwell clock")
                            .accessibilityLabel(routeDwellTrace)
                            .accessibilityIdentifier("validation.dwellClockTrace")
                    }
                    if ValidationFixture.tightTurns {
                        Text("Route capture").accessibilityLabel(String(routeTurnPages.count))
                            .accessibilityIdentifier("validation.turnCapture")
                        HStack(spacing: 0) {
                            ForEach(routeTurnPages.indices, id: \.self) { page in
                                Text(String(page + 1)).accessibilityLabel(routeTurnPages[page])
                                    .accessibilityIdentifier("validation.turnPage.\(page)")
                            }
                        }
                    }
                }
                if ValidationFixture.scenario == "import-root" {
                    Button("Open validation GPX") {
                        let url = FileManager.default.temporaryDirectory.appendingPathComponent("root-flow.gpx")
                        try? Data(ValidationImportHarness.valid.utf8).write(to:url)
                        NotificationCenter.default.post(name:.elsepinImportGPX,object:url)
                    }.accessibilityIdentifier("validation.openGPX")
                }
                if let files = ValidationFixture.nativeGPXFiles {
                    ValidationFixtureExporter(files: ValidationNativeGPX.exportableFiles(for: files),
                        onExported: ValidationNativeGPX.observeExport)
                }
                if ValidationFixture.nativeGPXRoundTrip || ValidationFixture.nativeGPXFiles == .sizes
                    || ValidationFixture.nativeGPXFiles == .genericData {
                    Button("Read GPX routes from disk") {
                        do {
                            if ValidationFixture.nativeGPXRoundTrip {
                                nativeGPXDiskReport = try ValidationNativeGPX.roundTripDiskReport()
                            } else if let files = ValidationFixture.nativeGPXFiles {
                                nativeGPXDiskReport = try ValidationNativeGPX.diskReport(for: files)
                            }
                        }
                        catch { nativeGPXDiskReport = error.localizedDescription }
                    }.accessibilityIdentifier("validation.readGPXDiskReport")
                    Text(nativeGPXDiskReport).lineLimit(1)
                        .accessibilityIdentifier("validation.gpxDiskReport")
                }
                if ValidationFixture.scenario == "held-location" {
                    Text("\(session.commandGeneration)")
                        .accessibilityIdentifier("validation.commandGeneration")
                }
                if ValidationFixture.scenario == "home-solid-pin-layout" {
                    HStack {
                        Button("Select short address") { session.selectPin(ValidationFixture.points[0], name: "Oak entrance") }
                        Button("Select long address") { session.selectPin(ValidationFixture.points[2], name: "Oak entrance") }
                        if ValidationFixture.largeText {
                            Button("Select address only") { session.selectPin(ValidationFixture.addressOnlyPinLayoutPoint) }
                        }
                    }
                    .buttonStyle(.bordered)
                }
                if ValidationFixture.scenario == "pin-address-refresh" {
                    HStack {
                        Button(action: checkSavedAddressRefresh) {
                            Text("Check saved address refresh").frame(minHeight: 44).contentShape(Rectangle())
                        }
                        Button {
                            guard var snapshot = session.savedPin(at: ValidationFixture.points[0]) else { return }
                            snapshot.address = "Outdated address"
                            pinAddressReport = ""
                            stalePinDraft = PinDraft(place: snapshot, center: snapshot.coordinate)
                        } label: {
                            Text("Edit pin from old snapshot").frame(minHeight: 44).contentShape(Rectangle())
                        }
                    }
                    Text(pinAddressReport).accessibilityIdentifier("validation.pinAddressReport")
                }
                if ValidationFixture.scenario == "route-camera", let simulated = session.simulated {
                    Text(simulated.latitude < 40 ? "Previous location held" : "Route location accepted")
                        .accessibilityIdentifier("validation.routeCameraLocation")
                    if simulated.latitude < 40 {
                        if session.activeRoute == nil {
                            Button("Start route fixture") {
                                _ = session.followRoute(ValidationFixture.route, pairing: pairing, smoothing: false)
                            }.accessibilityIdentifier("validation.startCameraRoute").frame(minHeight: 44)
                        } else {
                            Button("Accept first route location") {
                                LocationEngine.releaseRouteCameraWrite()
                            }.accessibilityIdentifier("validation.releaseRouteCameraWrite").frame(minHeight: 44)
                        }
                    }
                }
                if ValidationFixture.scenario == "route-directions-step",
                   ValidationFixture.routeSeekResult != nil, session.routeJumping {
                    Button("Finish route jump write") {
                        LocationEngine.releaseRouteSeekWrite()
                    }.accessibilityIdentifier("validation.releaseRouteSeekWrite").frame(minHeight: 44)
                }
                if sessionScenario && !runSession {
                    Button("Start validation session") { runSession = true }
                        .accessibilityIdentifier("validation.start")
                        .disabled(!permissionsReady)
                        .frame(minHeight: 44)
                }
                }.font(.system(size: 9, weight: .bold))
                    .padding(2)
                    .background(.yellow, in: RoundedRectangle(cornerRadius: 3))
                    .foregroundStyle(.black)
                if !ProcessInfo.processInfo.arguments.contains("--guided-capture") || (sessionScenario && !runSession) {
                    overlay
                }
            }
            .sheet(isPresented: $showSearch) {
                RoutePlaceSearchSheet(title: "Test search",
                    nearbySearchRegion: ValidationFixture.scenario == "search-cache"
                        ? MKCoordinateRegion(center: ValidationFixture.points[0], latitudinalMeters: 12_000, longitudinalMeters: 12_000) : nil,
                    onPreviewTeleport: ValidationFixture.scenario == "search-cache" ? { _ in } : nil,
                    onChoose: { _ in showSearch = false })
                    .environmentObject(library)
                    .safeAreaInset(edge: .bottom) {
                        if ValidationFixture.scenario == "search-cache" {
                            HStack {
                                Button("Read search count") { searchProviderCount = PlaceSearchRequest.cacheProbeRequests }
                                Text(String(searchProviderCount)).accessibilityIdentifier("validation.searchProviderCount")
                            }
                        }
                    }
            }
            .sheet(item: $stalePinDraft) { draft in PinEditor(draft: draft) }
            .environmentObject(session).environmentObject(session.recovery)
            .environmentObject(session.reliability).environmentObject(pairing)
            .environmentObject(preferences).environmentObject(privacy)
            .environmentObject(updates).environmentObject(reset)
            .environmentObject(library)
            .environment(\.elsepinVisualStyle, preferences.visualStyle)
            .environment(\.elsepinIconDesign, preferences.iconSelection.design)
            .environment(\.stopNetworkPathOverride, ValidationFixture.stopNetworkPath)
            .environment(\.dynamicTypeSize, ValidationFixture.largeText ? .accessibility5 : .large)
            .preferredColorScheme(colorScheme)
            .tint(ElsepinPalette.color(.accent, style: preferences.visualStyle))
            .onReceive(NotificationCenter.default.publisher(for: ValidationFixture.routeReplacementRequest)) { _ in
                Task { await replaceRoute() }
            }
            .task {
                guard !started else { return }; started = true
                preferences.liveActivities = false; preferences.connectionAlerts = false
                if ValidationFixture.mapZoomWorkload == "route" {
                    _ = session.followRoute(ValidationFixture.mapZoomRoute(), pairing: pairing, smoothing: false)
                }
                // Settle the real system permission before timing the synthetic
                // connecting state. This never changes production permission flow.
                if sessionScenario || ValidationFixture.routeReconnect || ValidationFixture.routePace {
                    _ = await SessionNotifications.shared.requestPermission()
                    permissionsReady = true
                }
                if ValidationFixture.scenario == "pin-address-refresh" {
                    let destination = ValidationFixture.points[0]
                    let adjacent = CLLocationCoordinate2D(latitude: destination.latitude + 0.00001, longitude: destination.longitude)
                    session.pushNamedRecent(name: "My saved destination", coordinate: destination)
                    session.selectPin(adjacent, name: "Explicit neighboring label")
                    session.selectPin(destination)
                } else if !sessionScenario && !session.reopenedWithoutConnection && !ValidationFixture.firstLaunch && !ValidationFixture.routeReconnect
                            && !ValidationFixture.routePace && !ValidationFixture.scenario.hasPrefix("home-") {
                    session.selectPin(ValidationFixture.points[0], name: "Test garden entrance")
                }
                if ValidationFixture.scenario == "pin-adjustment" {
                    preferences.mapPinSize = 48
                    preferences.mapPinVisibilityMiles = 20
                    session.selectPin(ValidationFixture.points[1], name: ValidationFixture.longName)
                }
                if ["search", "search-cache"].contains(ValidationFixture.scenario) { showSearch = true }
            }
            .task(id: session.activeRoute?.id) {
                guard ValidationFixture.scenario == "moving", let route = session.activeRoute,
                      let index = await route.prepareSnapIndex(), !Task.isCancelled,
                      session.activeRoute?.id == route.id else { return }
                // Observe the actual shared production cache and perform a query.
                // No parallel fixture index or runtime backend override is used.
                let copy = route
                let reused = await copy.prepareSnapIndex()
                guard !Task.isCancelled, session.activeRoute?.id == route.id else { return }
                let match = index.nearest(to: route.track.point(at: route.track.length * 0.4),
                                          preferredDistance: route.track.length * 0.4)
                routeIndexBackend = reused === index && match != nil ? index.backend.rawValue : "failed"
            }
            .task(id: runSession) {
                guard runSession else { return }
                    if ValidationFixture.tightTurns {
                        session.changeTravelMode(.drive)
                        session.setSpeedMPH(ValidationFixture.tightTurnSpeed, for: .drive)
                        DeveloperLogStore.shared.setEnabled(true)
                        DeveloperLogObserver.shared.startRouteTurnCapture()
                        guard session.followRoute(ValidationFixture.route, pairing: pairing, smoothing: false) else { return }
                        // Collect independently of XCTest taps and accessibility snapshot latency.
                        do {
                            try await Task.sleep(for: .seconds(12))
                            DeveloperLogObserver.shared.finishRouteTurnCapture(reason: "validation_window")
                            let data = try await DeveloperLogStore.shared.export()
                            routeTurnPages = currentTightTurnPages(in: data)
                        } catch { return }
                        return
                    }
                    if ValidationFixture.scenario == "route-camera" {
                        _ = session.teleport(to: CLLocationCoordinate2D(latitude: 37.779, longitude: -122.419), pairing: pairing)
                        return
                    }
                    if ValidationFixture.routeIdentityScenario,
                       ValidationFixture.scenario != "route-identity-unsaved",
                       let trip = library.trips.first(where: { $0.name == ValidationFixture.longName }),
                       let route = trip.plannedRoute {
                        if session.followRoute(route, pairing: pairing, smoothing: trip.smoothMovement) {
                            session.rememberSavedTrip(trip.id, routeID: route.id)
                        }
                    } else {
                        _ = session.followRoute(ValidationFixture.route, pairing: pairing, smoothing: false)
                    }
                    if ValidationFixture.scenario == "paused" {
                        for _ in 0..<50 where session.effectivePhase != .active {
                            try? await Task.sleep(for: .milliseconds(100))
                        }
                        session.toggleRoutePause()
                    }
            }
    }
}

private func currentTightTurnPages(in export: Data) -> [String] {
    let lines = String(decoding: export, as: UTF8.self).split(separator: "\n")
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    guard let header = lines.first,
          let info = try? decoder.decode(DeveloperLogEvent.self, from: Data(header.utf8)),
          info.event == "export_information" else { return [] }

    var capture: String?
    var finished = false
    var pages: [String] = []
    for line in lines.dropFirst() where line.contains("\"event\":\"route_turn_capture_") {
        guard let record = try? decoder.decode(DeveloperLogEvent.self, from: Data(line.utf8)),
              record.process == info.process, let id = record.details["capture"] else { continue }
        if record.event == "route_turn_capture_started" {
            capture = id
            finished = false
            pages = []
        } else if id == capture, !finished {
            if record.event == "route_turn_capture_samples", let samples = record.details["samples"] {
                pages.append(samples)
            }
            if record.event == "route_turn_capture_finished" { finished = true }
        }
    }
    return finished ? pages : []
}

// A visual study for the iPhone simulator. It is compiled only in the validation app.
struct NativeFavoritesConcept: View {
    @Environment(\.elsepinVisualStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var category = "Favorites"
    @Namespace private var selection

    private struct Place: Identifiable {
        let name: String
        let detail: String
        let kind: String
        var id: String { name }

        var symbol: String {
            switch kind {
            case "Routes": return "point.topleft.down.to.point.bottomright.curvepath"
            case "Areas": return "square.dashed"
            default: return "mappin"
            }
        }
        var color: Color {
            switch kind {
            case "Routes": return Color(red: 0.50, green: 0.83, blue: 0.75)
            case "Areas": return Color(red: 0.91, green: 0.74, blue: 0.45)
            default: return Color(red: 0.80, green: 0.69, blue: 0.97)
            }
        }
    }

    private let rows = [
        Place(name: "Crystal Cove", detail: "Pin · Laguna Beach", kind: "Pins"),
        Place(name: "Coast Highway", detail: "Driving route · 8.4 mi", kind: "Routes"),
        Place(name: "Back Bay", detail: "Named area · Newport Beach", kind: "Areas"),
        Place(name: "Lido Marina", detail: "Pin · Newport Beach", kind: "Pins"),
        Place(name: "Balboa Pier", detail: "Pin · Balboa Peninsula", kind: "Pins"),
        Place(name: "Harbor Walk", detail: "Walking route · 1.2 mi", kind: "Routes")
    ]

    private var visibleRows: [Place] {
        category == "Favorites" ? rows : rows.filter { $0.kind == category }
    }
    private var accent: Color { ElsepinPalette.color(.accent, style: style) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                Text("Library").elsepinTitle(.largeTitle)
                HStack(spacing: 0) {
                    ForEach(["Favorites", "Pins", "Routes", "Areas"], id: \.self) { label in
                        Button { category = label } label: {
                            Text(label)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(category == label ? accent : Color.primary)
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .contentShape(Rectangle())
                                .background {
                                    if category == label {
                                        Capsule().fill(Color.black.opacity(0.36))
                                            .matchedGeometryEffect(id: "current", in: selection)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(category == label ? .isSelected : [])
                        .accessibilityIdentifier("concept.category." + label)
                    }
                }
                .padding(3)
                .background(.regularMaterial, in: Capsule())
                .animation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0), value: category)
                VStack(spacing: 0) {
                    ForEach(visibleRows) { row in
                        HStack(spacing: 12) {
                            Image(systemName: row.symbol)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(row.color)
                                .frame(width: 29, height: 29)
                                .background(row.color.opacity(0.19), in: Circle())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(row.name).elsepinTitle(.body, fallbackWeight: .semibold)
                                Text(row.detail).elsepinSupportingText(.subheadline)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "ellipsis")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(accent)
                                .frame(width: 34, height: 44)
                                .accessibilityLabel("More actions for " + row.name)
                        }
                        .padding(.leading, 16).padding(.trailing, 8)
                        .frame(minHeight: 66)
                        if row.id != visibleRows.last?.id { Divider().padding(.leading, 57) }
                    }
                }
                .background(ElsepinPalette.color(.surface, style: style), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 12)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Image(systemName: "plus")
                .font(.body.weight(.semibold))
                .foregroundStyle(accent)
                .frame(width: 48, height: 48)
                .elsepinGlass(.interactive, allowInLowPower: false, in: Circle())
                .padding(.trailing, 20).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityLabel("Add to Library")
        }
        .background { ElsepinCanvas() }
    }
}
