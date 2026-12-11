import SwiftUI
import MapKit

struct ArrivalControls: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var planner: RoutePlanner
    @EnvironmentObject private var pairing: PairingStore
    var body: some View {
        if let next = session.nextRoutePlan {
            VStack(alignment: .leading, spacing: 6) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    Label("Next: \(next.route.destination.name)", systemImage: "arrow.turn.down.right")
                        .font(.subheadline.weight(.semibold)).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Cancel next route") { session.cancelNextRoute() }.font(.caption).frame(minHeight: 44)
                }
                if let due = session.nextRouteDueAt, due > Date() {
                    HStack(spacing: 4) {
                        Text("Starts in")
                        Text(timerInterval: Date()...due, countsDown: true).monospacedDigit()
                    }.font(.caption).foregroundStyle(.secondary)
                } else if session.journey?.state == .arrived, !next.automatically {
                    Button("Start next route", systemImage: "play.fill") { _ = session.startNextRoute(pairing: pairing) }
                        .disabled(session.isBusy || session.effectivePhase != .active).frame(minHeight: 44)
                } else {
                    Text(next.automatically ? "Continues automatically · \(next.summary)" : "Waits for your Start after arrival")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        } else if session.journey?.state == .arrived {
            VStack(spacing: 8) {
                Picker("Next", selection: $session.arrivalChoice) {
                    ForEach(ArrivalChoice.allCases) { Text($0.title).tag($0) }
                }.pickerStyle(.menu)
                if planner.continuationLoading {
                    HStack {
                        ProgressView("Finding connecting path…")
                        Spacer()
                        Button("Cancel") { planner.cancel() }.frame(minHeight: 44)
                    }.font(.caption)
                } else if session.arrivalChoice != .stay {
                    Button { planner.previewContinuation(choice: session.arrivalChoice, session: session) } label: {
                        Label(session.arrivalChoice.actionTitle, systemImage: "map")
                            .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.bordered).disabled(session.isBusy)
                }
                if let error = planner.error { Text(error).font(.caption).foregroundStyle(ElsepinTheme.statusWarn) }
            }
        }
    }
}

struct SavedTripsSection: View {
    @Environment(\.interfaceScale) private var scale
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var library: TripLibrary
    @EnvironmentObject private var session: SpoofSession
    let onChoose: (SavedTrip) -> Void
    let favoritesOnly: Bool
    let search: String
    let folders: [String]
    @Binding var collapsedFolders: Set<String>
    @State private var editingPath: SavedTrip?
    @State private var folderTrip: SavedTrip?
    @State private var historyTrip: SavedTrip?
    @State private var renaming: SavedTrip?
    @State private var deletingTrip: SavedTrip?
    @State private var name = ""
    @State private var copyNotice: String?

    var body: some View {
        sections
            .sheet(item: $historyTrip) { trip in TripEditHistoryView(tripID: trip.id) }
            .sheet(item: $editingPath) { trip in
                PathEditorSheet(title: "Edit path", points: trip.points, hasStops: !trip.stops.isEmpty || !(trip.travelSections ?? []).isEmpty) { points in
                    library.replaceDrawnPath(trip, points: points) ? nil : library.error ?? "Couldn't save this path."
                }
            }
            .sheet(item: $folderTrip) { trip in
                LibraryFolderSheet(current: trip.folder, folders: folders) { library.move(trip, folder: $0) }
            }
            .loggedAlert("Rename trip", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Trip name", text: $name)
                Button("Cancel", role: .cancel) { renaming = nil }
                Button("Save") { if let renaming { library.rename(renaming, to: name) }; renaming = nil }
            }
            .loggedAlert("Delete route?", isPresented: Binding(get: { deletingTrip != nil }, set: { if !$0 { deletingTrip = nil } })) {
                Button("Cancel", role: .cancel) { deletingTrip = nil }
                if let trip = deletingTrip {
                    Button("Delete route", role: .destructive) {
                        if session.activeSavedTripID != trip.id { library.remove(trip) }
                        deletingTrip = nil
                    }
                    .disabled(session.activeSavedTripID == trip.id)
                }
            } message: {
                Text("\(deletingTrip?.name ?? "This route") will move to Recently Deleted.")
            }
            .task(id: copyNotice) {
                guard copyNotice != nil else { return }
                do { try await Task.sleep(nanoseconds: 4_000_000_000) } catch { return }
                copyNotice = nil
            }
    }

    @ViewBuilder private var sections: some View {
        if !library.isReady {
            Section { TripLibraryLoadStatus() }.elsepinSettingsRows()
        } else {
            let query = SavedNameSearch.Query(search)
            let trips = library.trips.filter { (!favoritesOnly || $0.isFavorite) && query.matches(trip: $0) }
            if favoritesOnly {
                if !trips.isEmpty {
                    Section("Routes") {
                        ForEach(trips) { tripRow($0) }
                    }.elsepinSettingsRows()
                }
            } else {
                let hasQuery = !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                let groups = Dictionary(grouping: trips, by: \.folder)
                if trips.isEmpty {
                    Section {
                        Text(hasQuery ? "No matching routes" : "No routes").elsepinSupportingText()
                    }.elsepinSettingsRows()
                }
                if let unfiled = groups[nil] {
                    Section {
                        ForEach(unfiled) { tripRow($0) }
                    }.elsepinSettingsRows()
                }
                ForEach(groups.keys.compactMap { $0 }.sorted(), id: \.self) { folder in
                    LibraryFolderSection(title: folder, identifier: "library.routeFolder." + folder,
                                         collapsedFolders: $collapsedFolders, revealsMatches: hasQuery) {
                        ForEach(groups[folder] ?? []) { tripRow($0) }
                    }
                }
            }
            if copyNotice != nil || library.error != nil || session.journey != nil {
                Section {
                    if let copyNotice {
                        Label(copyNotice, systemImage: "checkmark.circle").font(.caption).foregroundStyle(.secondary)
                    }
                    if let error = library.error {
                        Text(error).font(.caption).foregroundStyle(ElsepinTheme.statusWarn)
                    }
                    if session.journey != nil {
                        Text("Stop your current route before opening another.").elsepinSupportingText()
                    }
                }.elsepinSettingsRows()
            }
        }
    }

    private func tripRow(_ trip: SavedTrip) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            Button { onChoose(trip) } label: {
                HStack(spacing: 12) {
                    if !typeSize.isAccessibilitySize {
                        ElsepinRowIcon(symbol: trip.mode.icon).frame(width: 40)
                    }
                    VStack(alignment: .leading, spacing: 4 + scale.extraTextSpacing) {
                        Text(trip.name).elsepinTitle(.body, fallbackWeight: .semibold).foregroundStyle(.primary)
                        Text("\(trip.originName) → \(trip.destinationName)")
                            .font(.footnote).foregroundStyle(.secondary).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        Text("\(trip.mode.title) · \(trip.stops.count) \(trip.stops.count == 1 ? "stop" : "stops")")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless).disabled(session.journey != nil || session.isBusy)
            Menu { tripActions(trip) } label: {
                Image(systemName: "ellipsis").font(.body.weight(.medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }.buttonStyle(.borderless).accessibilityLabel("Options for \(trip.name)")
        }
        .contextMenu { tripActions(trip) }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button { duplicate(trip, edit: false) } label: { Label("Duplicate", systemImage: "doc.on.doc") }.tint(ElsepinTheme.accent)
            Button("History") { historyTrip = trip }.tint(.indigo)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", systemImage: "trash") { deletingTrip = trip }
                .tint(.red).disabled(session.activeSavedTripID == trip.id)
            Button(trip.isFavorite ? "Unfavorite" : "Favorite", systemImage: trip.isFavorite ? "star.slash" : "star") {
                library.toggleFavorite(trip)
            }.tint(.orange)
            Button("Rename", systemImage: "pencil") { renaming = trip; name = trip.name }.tint(.gray)
        }
    }

    @ViewBuilder private func tripActions(_ trip: SavedTrip) -> some View {
        Button(trip.isFavorite ? "Remove favorite" : "Favorite route", systemImage: trip.isFavorite ? "star.slash" : "star") { library.toggleFavorite(trip) }
        Button("Duplicate", systemImage: "doc.on.doc") { duplicate(trip, edit: false) }
        Button("Duplicate and edit", systemImage: "square.and.pencil") { duplicate(trip, edit: true) }
            .disabled(session.journey != nil || session.isBusy)
        Divider()
        if trip.source == .drawn {
            Button("Edit path", systemImage: "point.topleft.down.to.point.bottomright.curvepath") { editingPath = trip }
                .disabled(session.journey != nil || session.isBusy)
        }
        Button("Rename", systemImage: "pencil") { renaming = trip; name = trip.name }
        Button("Edit history", systemImage: "clock.arrow.circlepath") { historyTrip = trip }
        Button("Move to folder…", systemImage: "folder") { folderTrip = trip }
        Divider()
        Button("Delete route", systemImage: "trash", role: .destructive) { deletingTrip = trip }
            .disabled(session.activeSavedTripID == trip.id)
    }
    private func duplicate(_ trip: SavedTrip, edit: Bool) {
        guard !edit || (session.journey == nil && !session.isBusy) else { return }
        copyNotice = nil
        guard let copy = library.duplicate(trip) else { return }
        copyNotice = "Saved \(copy.name)"
        if edit { onChoose(copy) }
    }
}

struct AddPathStopSheet: View {
    let route: PlannedRoute
    var liveRoute = false
    let onAdd: (String, Double, Double, SimulatedTrafficLight?) -> String?
    @EnvironmentObject private var session: SpoofSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.elsepinEditorEmbedded) private var embedded
    @State private var fraction = 0.5
    @State private var name = ""
    @State private var waitSeconds = 60.0
    @State private var signal: SimulatedTrafficLight?
    @State private var error: String?
    @State private var fullMap = false
    @State private var initialized = false
    var body: some View {
        ElsepinEditorContainer {
            Form {
                Section {
                    PreparedRouteMap(route: route) { line in
                        Map(initialPosition: .automatic, interactionModes: [.pan, .zoom]) {
                            if let line { MapPolyline(line).stroke(ElsepinTheme.accent, lineWidth: 4) }
                            Marker("Stop", coordinate: route.track.point(at: fraction * route.track.length).coordinate).tint(.orange)
                            if liveRoute, session.activeRoute?.id == route.id, let progress = session.journey {
                                Marker("Current route position", systemImage: "location.fill", coordinate: route.track.point(at: progress.travelledMetres).coordinate).tint(ElsepinTheme.accentSecondary)
                            }
                        }
                    }.frame(height: 190)
                    .overlay(alignment: .bottomTrailing) {
                        Button { fullMap = true } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .frame(width: 44, height: 44).elsepinGlass(.regular, in: Circle())
                        }.buttonStyle(.plain).padding(8).accessibilityLabel("Choose pause on full-screen map")
                    }
                    Text("\(JourneyText.distance(fraction * route.track.length)) from start")
                    Slider(value: $fraction, in: 0...1).accessibilityLabel("Stop position along route")
                        .onChange(of: fraction) { _, _ in error = nil }
                    if liveRoute, let progress = session.journey {
                        Text("Current progress: \(JourneyText.distance(progress.travelledMetres)) from start")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    TextField("Stop name", text: $name)
                    RouteStopWaitControl(seconds: $waitSeconds, signal: $signal)
                    if let error { Text(error).font(.caption).foregroundStyle(ElsepinTheme.statusWarn) }
                } footer: { Text(liveRoute
                    ? "The route keeps moving. Choose a point ahead; if you pass it before tapping Add, choose a later point. Your current pause and progress stay intact."
                    : "Adds a pause on this exact path. Use the slider to choose its position.") }
            }
            .elsepinScreen().loggedNavigationTitle("Pause along path").navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $fullMap) {
                RouteStopMapSelection(route: route, fromMetres: liveRoute ? session.journey?.travelledMetres ?? 0 : 0) { place, metres in
                    fraction = min(1, max(0, metres / route.track.length))
                    let distance = route.track.point(at: metres).distance(to: RoutePoint(place.coordinate))
                    name = distance > 25 ? "Near \(place.name)" : place.name
                    error = nil
                }
            }
            .onAppear {
                if !initialized, liveRoute, let progress = session.journey {
                    fraction = min(1, progress.fraction + (1 - progress.fraction) / 2)
                }
                initialized = true
            }
            .toolbar {
                if !embedded { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        error = onAdd(name, fraction, waitSeconds, signal)
                        if error == nil { dismiss() }
                    }
                }
            }
        }
    }
}

struct RouteExtrasControls: View {
    @EnvironmentObject private var session: SpoofSession
    var body: some View {
        if let stop = session.currentStop {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(stop.signal == nil ? stop.name : "Red light · \(stop.name)").lineLimit(1)
                    Text("\(session.routePaused ? "Paused · " : "")\(StopDuration.formatted(ceil(session.stopProgress.remainingSeconds))) left")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Button { session.continueFromStop() } label: {
                    Text("Continue now").padding(.horizontal, 8).frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(!session.canEditRouteMovement || !session.isSpoofing)
            }.font(.caption.weight(.semibold))
        }
    }
}
