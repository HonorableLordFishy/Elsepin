import SwiftUI
import UIKit

struct SessionSettingsSections: View {
    enum Category { case activity, warnings, connection }
    var category: Category = .activity
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var preferences: SessionPreferences
    var body: some View {
        if category == .activity {
            Section("Preview") { ElsepinActivityPreview() }.listRowBackground(Color.clear)
            Section {
                Toggle(isOn: $preferences.liveActivities) {
                    Label("Enable Live Activities", systemImage: "platter.filled.top.iphone")
                }
                if preferences.liveActivities { ActivityAvailabilityRow(controller: session.activity) }
            } footer: {
                if !preferences.liveActivities {
                    Text("Turn on Live Activities to customize the Lock Screen and Dynamic Island.")
                }
            }.elsepinSettingsRows()
            Section("Lock Screen") {
                Toggle("Hide location name", isOn: $preferences.hideLocation)
                Toggle("Show route progress", isOn: $preferences.lockScreenProgress)
            }.elsepinSettingsRows().disabled(!preferences.liveActivities)
            Section("Dynamic Island") {
                Toggle("Hide location name", isOn: $preferences.hideIslandLocation)
                Toggle("Show route progress", isOn: $preferences.islandProgress)
                Toggle("Show update timer", isOn: $preferences.islandTimer)
            }.elsepinSettingsRows().disabled(!preferences.liveActivities)
            Section {
                Toggle("Show Find My iPhone status", isOn: $preferences.showFindMyStatus)
                Toggle("Show Life360 status", isOn: $preferences.showLife360Status)
            } header: { Text("Service status") } footer: {
                Text("Hiding a status keeps its checks running. Manage checks in Find My & Life360.")
            }.elsepinSettingsRows().disabled(!preferences.liveActivities)
            Section {
                SettingsHelp(lines: [
                    "Touch and hold the Dynamic Island for details. iOS decides where the activity appears.",
                    "Use the map’s tag button to name a spot within about 5 meters. For a larger place, open Areas in the Library.",
                    "These names appear only in Elsepin."
                ])
            }.elsepinSettingsRows()
        }
        if category == .warnings {
            Section {
                Toggle("Connection warnings", isOn: $preferences.connectionAlerts)
                Picker("Session reminder", selection: $preferences.reminderMinutes) {
                    Text("Off").tag(0)
                    Text("15 minutes").tag(15)
                    Text("30 minutes").tag(30)
                    Text("1 hour").tag(60)
                    Text("2 hours").tag(120)
                }
                if !session.notificationPermission {
                    Button("Enable notifications") { session.enableNotifications() }
                    Button("Open iPhone notification settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
                SettingsHelp(lines: [
                    "Elsepin warns you when it detects a connection problem. It can only check while iOS lets it run.",
                    "Focus or notification settings can silence warnings. A reminder never stops your session."
                ])
            }.elsepinSettingsRows()
        }
        if category == .connection {
            Section("Status") {
                ForegroundTimeline { _ in
                    LabeledContent("Connection") {
                        Text(session.statusTitle)
                            .foregroundStyle(session.showsClosedSessionNotice ? Color.secondary : session.effectivePhase.color)
                    }
                }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Last iPhone acknowledgement")
                        if let last = session.lastConfirmedAt { Text(last, style: .relative).font(.caption) }
                        else { Text("No update acknowledged").font(.caption) }
                    }
                    Spacer(minLength: 4)
                    SessionRetryButton()
                    if session.clearUnconfirmed {
                        Button { session.retryClear(pairing: pairing) } label: {
                            if session.isStopping { ProgressView("Clearing…") }
                            else { Text("Retry clear") }
                        }.buttonStyle(ElsepinActionStyle(kind: .secondary, immediatePress: true, compact: true))
                        .disabled(session.isStopping)
                    }
                }
                if let error = session.lastError { Text(error).font(.footnote).foregroundStyle(ElsepinTheme.statusWarn) }
                if session.hasSession {
                    StopSpoofingButton { Text(session.stopButtonTitle).frame(minHeight: 44) }
                        .disabled(session.isStopping)
                }
                NavigationLink("Connection help") {
                    List {
                        Section {
                            Text("An accepted update records the last command this iPhone acknowledged. After a disconnect, the location may still be set.")
                            LocalDevVPNControlRow()
                        } footer: {
                            Text("To reconnect, join Wi-Fi or a hotspot and enable LocalDevVPN. Return to Elsepin to retry or stop.")
                        }.elsepinSettingsRows()
                    }
                    .elsepinSettingsScreen()
                    .navigationTitle("Connection help")
                    .navigationBarTitleDisplayMode(.inline)
                }
            }.elsepinSettingsRows()
            Section("Connection checks") {
                Stepper(value: $preferences.connectionCheckSeconds, in: 3...15) {
                    LabeledContent("Check every", value: "\(preferences.connectionCheckSeconds) seconds")
                }.frame(minHeight: 44)
                Text("Updates Elsepin’s connection status, Live Activity, and Dynamic Island. Shorter intervals use more battery. Apple’s Find My refresh timing is separate.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.elsepinSettingsRows()
        }
    }


}

struct ActivityAvailabilityRow: View {
    @ObservedObject var controller: SessionActivityController
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if scenePhase == .active, let issue = controller.availabilityIssue {
            Label(issue, systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// Static samples respond to preferences without starting an activity or timer.
private struct ElsepinActivityPreview: View {
    @EnvironmentObject private var preferences: SessionPreferences
    @State private var onIsland = false

    var body: some View {
        let now = Date(timeIntervalSinceReferenceDate: 0)
        let sample = SessionSnapshot(phase: .active, startedAt: now, lastConfirmedAt: now, place: preferences.hideLocation ? nil : "Home",
            lowPower: false, journey: JourneyActivity(state: .moving, progress: 0.42, remainingMetres: 960, estimatedArrival: nil),
            islandPlace: preferences.hideIslandLocation ? nil : "Home", lockScreenShowsProgress: preferences.lockScreenProgress,
            islandShowsProgress: preferences.islandProgress, visualStyle: preferences.visualStyle.rawValue,
            iconDesign: preferences.iconSelection.design.rawValue)
        let palette = ActivityPalette(sample)
        VStack(spacing: 12) {
            Picker("Preview surface", selection: $onIsland) {
                Text("Lock Screen").tag(false)
                Text("Dynamic Island").tag(true)
            }.pickerStyle(.segmented)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    ActivityBrand(state: sample)
                    Spacer()
                    if !onIsland || preferences.islandTimer {
                        Text("Sent 0:00").font(.caption.monospacedDigit()).foregroundStyle(palette.color(.muted))
                    }
                }
                ActivityContentDetails(state: sample, onIsland: onIsland, systemIsStale: false, now: now)
            }
            .padding(16)
            .background(onIsland ? Color.black : palette.color(.canvas), in: RoundedRectangle(cornerRadius: 22))
        }
    }
}
