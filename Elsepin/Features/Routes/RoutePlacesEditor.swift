import SwiftUI

/// Edit a draft only. Applying geometry changes rebuilds directions before Start.
struct RoutePlacesEditor: View {
    let onSave: ([TripWaypoint], Bool) -> Void
    private let referenceRoute: PlannedRoute
    /// Names as they arrived. An unchanged legacy label over the cap stays valid;
    /// a replacement must pass `NameLimit`.
    private let originalNames: [UUID: String]
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var preferences: SessionPreferences
    @State private var places: [TripWaypoint]
    @State private var savePlaces = false
    @State private var addStop = false
    @State private var insertedMetres: [UUID: Double] = [:]
    static let startID = UUID(uuidString: "A6000000-0000-0000-0000-000000000002")!

    init(route: PlannedRoute, waypoints: [TripWaypoint], onSave: @escaping ([TripWaypoint], Bool) -> Void) {
        self.onSave = onSave
        referenceRoute = route
        let initial =
            [TripWaypoint(id: Self.startID, name: route.origin.name, point: RoutePoint(route.origin.coordinate), waitSeconds: 0)] + waypoints +
            [TripWaypoint(id: RouteLegChoice.destinationID, name: route.destination.name, point: RoutePoint(route.destination.coordinate), waitSeconds: 0)]
        _places = State(initialValue: initial)
        originalNames = initial.reduce(into: [:]) { names, place in names[place.id] = place.name }
    }
    var body: some View {
        ElsepinEditorContainer {
            List {
                Section {
                    ForEach($places) { $place in
                        NavigationLink {
                            RoutePlaceDetailEditor(place: $place, isStop: place.id != Self.startID && place.id != RouteLegChoice.destinationID,
                                                   originalName: originalNames[place.id])
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(place.id == Self.startID ? "Start" : place.id == RouteLegChoice.destinationID ? "Destination" : "Stop")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(place.name).font(.headline)
                                if preferences.mapInterface.showCoordinates {
                                    Text(String(format: "%.5f, %.5f", place.point.latitude, place.point.longitude))
                                        .font(.caption.monospaced()).foregroundStyle(.secondary)
                                }
                            }.frame(minHeight: 50)
                        }
                        .swipeActions {
                            if place.id != Self.startID && place.id != RouteLegChoice.destinationID {
                                Button("Remove", role: .destructive) { places.removeAll { $0.id == place.id } }
                            }
                        }
                    }
                    Button { addStop = true } label: { Label("Add stop", systemImage: "plus.circle") }.disabled(places.count >= 10)
                } footer: { Text("Names and waits keep this path. Moving or removing a stop finds new directions. New or changed names use up to \(NameLimit.stop.maximumCharacters) characters; an unchanged name from an older trip stays valid.") }
                Section {
                    Toggle("Also save these places", isOn: $savePlaces)
                } footer: { Text("Adds these places to Saved and updates matching pin names. Turn off for trip-only names. Save the trip afterward to keep your edits.") }
            }
            .elsepinScreen().loggedNavigationTitle("Places & stops").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { onSave(places, savePlaces); dismiss() }
                        .disabled(places.contains { !$0.point.isValid || !NameLimit.stop.acceptsSave($0.name, replacing: originalNames[$0.id]) })
                }
            }
            .navigationDestination(isPresented: $addStop) {
                RouteStopSearchSheet(route: referenceRoute) { place, metres in
                    let stops = Array(places.dropFirst().dropLast())
                    let positions = stops.map { stop in
                        insertedMetres[stop.id] ?? referenceRoute.stops.first { $0.id == stop.id }?.metres ?? referenceRoute.track.length
                    }
                    let offset = RouteSearchCorridor.insertionIndex(at: metres, stopMetres: positions)
                    let waypoint = TripWaypoint(name: place.name, point: RoutePoint(place.coordinate))
                    insertedMetres[waypoint.id] = metres ?? referenceRoute.track.length
                    places.insert(waypoint, at: offset + 1)
                }
            }
        }
    }
}

private struct RoutePlaceDetailEditor: View {
    @Binding var place: TripWaypoint
    let isStop: Bool
    let originalName: String?
    @State private var search = false
    @State private var coordinates = false
    var body: some View {
        Form {
            Section("Name in this trip") {
                TextField("Place name", text: $place.name)
                // This is a label on the route, not a saved pin, route or area.
                // Show the current rule without discarding an existing long label.
                NameLimitCaption(text: place.name, existing: originalName, limit: .stop)
            }
            Section {
                Button { search = true } label: { Label("Change location", systemImage: "magnifyingglass") }
                DisclosureGroup("Coordinates (optional)", isExpanded: $coordinates) {
                    LabeledContent("Latitude") {
                        TextField("Latitude", value: Binding(get: { place.point.latitude }, set: {
                            place.point = RoutePoint(latitude: $0, longitude: place.point.longitude)
                        }), format: .number).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Longitude") {
                        TextField("Longitude", value: Binding(get: { place.point.longitude }, set: {
                            place.point = RoutePoint(latitude: place.point.latitude, longitude: $0)
                        }), format: .number).multilineTextAlignment(.trailing)
                    }
                    if !place.point.isValid { Text("Latitude must be −90 to 90; longitude −180 to 180.").foregroundStyle(ElsepinTheme.statusWarn) }
                }
            }
            if isStop {
                Section("Wait here") {
                    RouteStopWaitControl(seconds: $place.waitSeconds, signal: $place.signal)
                }
            }
        }
        .elsepinScreen().loggedNavigationTitle("Edit place").navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $search) {
            RoutePlaceSearchSheet(title: "Choose new location") { chosen in
                place.point = RoutePoint(chosen.coordinate)
                place.name = chosen.name
            }
        }
    }
}
