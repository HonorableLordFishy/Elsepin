import SwiftUI

struct HomeWidgetsSettingsView: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var library: TripLibrary
    @State private var selected: [String] = []
    @State private var primary = ""
    @State private var message: String?
    @State private var initializedGeneration: UUID?
    @State private var lastSaved: Selection?
    var body: some View {
        let ready = library.isReady && library.isCurrentWorkspace
        let choices = ready ? HomeWidgetPublisher.choices(places: session.savedPins, trips: library.trips) : []
        List {
            Section {
                SettingsHelp(title: "Add a widget", lines: [
                    "Hold an empty spot on your Home Screen → Edit → Add Widget → Elsepin.",
                    "Choose Location shortcut, then hold the added widget → Edit Widget. Pick any saved place or route start. Add more widgets and choose a different location for each.",
                    "Tapping only sets a preview pin. You must tap Teleport to pin in Elsepin, even when spoofing is already active. Your current session keeps running until you choose otherwise.",
                    "Favorite shortcut and Saved shortcuts use the shared selections below.",
                    "The medium widget shows 2 shortcuts; the large one shows 4. Some signing setups cannot share widget data; any error appears here."
                ])
            }.elsepinSettingsRows()
            if ready {
                if let message {
                    Section(HomeWidgetPublisher.available ? "Widget status" : "Signing permission missing") {
                        Text(message).font(.footnote).foregroundStyle(ElsepinTheme.statusWarn)
                    }.elsepinSettingsRows()
                }
                Section("Favorite shortcut") {
                    Picker("Show", selection: $primary) {
                        Text("First selected item").tag("")
                        ForEach(choices.filter { selected.contains($0.id.uuidString) }) { Text($0.title).tag($0.id.uuidString) }
                    }
                }.elsepinSettingsRows().disabled(!HomeWidgetPublisher.available)
                Section {
                    if choices.isEmpty { Text("Save a place or trip first.").foregroundStyle(.secondary) }
                    ForEach(choices) { item in
                        Toggle(item.title, isOn: Binding(get: { selected.contains(item.id.uuidString) }, set: { enabled in
                            if enabled { if selected.count < 4 { selected.append(item.id.uuidString) } }
                            else { selected.removeAll { $0 == item.id.uuidString }; if primary == item.id.uuidString { primary = "" } }
                        })).disabled(selected.count >= 4 && !selected.contains(item.id.uuidString))
                    }
                } header: { Text("Up to 4 saved shortcuts") } footer: {
                    Text("Selected names are visible on your Home Screen.")
                }.elsepinSettingsRows().disabled(!HomeWidgetPublisher.available)
            } else {
                Section { TripLibraryLoadStatus() }.elsepinSettingsRows()
            }
        }.elsepinSettingsScreen().loggedNavigationTitle("Home Screen widgets").navigationBarTitleDisplayMode(.inline)
        .onAppear { initializeIfReady(force: true) }
        .onChange(of: library.isReady) { _, _ in initializeIfReady() }
        .onChange(of: AppDataWorkspace.shared.context.generation) { _, _ in initializeIfReady() }
        .onChange(of: selected) { _, _ in save() }.onChange(of: primary) { _, _ in save() }
    }

    private func initializeIfReady(force: Bool = false) {
        guard library.isReady, library.isCurrentWorkspace else {
            initializedGeneration = nil
            lastSaved = nil
            message = nil
            return
        }
        let context = AppDataWorkspace.shared.context
        guard force || initializedGeneration != context.generation else { return }
        let choices = HomeWidgetPublisher.choices(places: session.savedPins, trips: library.trips)
        let available = Set(choices.map { $0.id.uuidString })
        let stored = context.defaults.stringArray(forKey: "locus.widget.selected")
            ?? Array(choices.prefix(4).map { $0.id.uuidString })
        let retained = stored.filter { available.contains($0) }
        let storedPrimary = context.defaults.string(forKey: "locus.widget.primary") ?? ""
        selected = retained
        primary = retained.contains(storedPrimary) ? storedPrimary : ""
        initializedGeneration = context.generation
        lastSaved = nil
        save()
    }

    private func save() {
        let context = AppDataWorkspace.shared.context
        guard library.isReady, library.isCurrentWorkspace,
              initializedGeneration == context.generation else { return }
        let selection = Selection(ids: selected, primary: primary)
        // Initialization updates both fields. Subsequent onChange callbacks must
        // not repeat the same writes/publication or persist an incomplete library.
        guard selection != lastSaved else { return }
        lastSaved = selection
        context.defaults.set(selection.ids, forKey: "locus.widget.selected")
        context.defaults.set(selection.primary, forKey: "locus.widget.primary")
        message = HomeWidgetPublisher.publish(places: session.savedPins, trips: library.trips)
    }

    private struct Selection: Equatable {
        let ids: [String]
        let primary: String
    }
}
