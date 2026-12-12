import SwiftUI

/// Session time includes pauses, held locations and changes of movement mode.
struct SessionSafetyView: View {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var preferences: SessionPreferences
    @EnvironmentObject private var pairing: PairingStore

    var body: some View {
        List {
            if session.hasSession, let start = session.startedAt {
                Section("Current session") {
                    TimelineView(.periodic(from: .now, by: 60)) { context in
                        sessionCard(start: start, now: context.date)
                    }
                    Button("Stop now", role: .destructive) { session.stop(pairing: pairing) }
                        .frame(minHeight: 44).accessibilityIdentifier("safety.stop")
                }.elsepinSettingsRows()
            }
            Section {
                durationPicker("Auto-stop", id: "limit", selection: $preferences.autoStopMinutes,
                               choices: SessionSafety.autoStopOptions)
                durationPicker("Check in", id: "interval", selection: $preferences.reminderMinutes,
                               choices: SessionSafety.checkInOptions)
            } header: {
                Text("Session limits")
            } footer: {
                Text("Time starts with the session and includes pauses and held locations. Check-ins never extend the deadline.")
            }.elsepinSettingsRows()
            Section {
                if let next = session.nextCheckIn, session.autoStopDeadline.map({ next < $0 }) ?? true {
                    LabeledContent("Next check-in") { Text(next, style: .time) }
                }
                if !session.notificationPermission {
                    Button("Enable notifications") { session.enableNotifications() }
                    Button("Open notification settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                } else {
                    Label("Notifications allowed", systemImage: "bell.badge")
                }
            } header: {
                Text("Away from the app")
            } footer: {
                Text("If iOS suspends Elsepin or the connection drops, Auto-stop may be delayed. Reopen Elsepin to check. If the location is still unconfirmed, use Retry clear.")
            }.elsepinSettingsRows()
            if session.clearUnconfirmed && !session.hasSession {
                Section {
                    Text("Location may still be simulated").font(.headline)
                    Button("Retry clear") { session.retryClear(pairing: pairing) }
                        .disabled(session.isStopping)
                }.elsepinSettingsRows()
            }
            Section {
                NavigationLink("Safety notice") { SafetyNoticeView() }
            }.elsepinSettingsRows()
        }.elsepinSettingsScreen().loggedNavigationTitle("Session safety")
            .navigationBarTitleDisplayMode(.inline)
    }

    private func sessionCard(start: Date, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let deadline = session.autoStopDeadline {
                Text("Auto-stop at \(deadline, style: .time)").font(.title2.weight(.semibold))
                Text("Started at \(start, style: .time)").elsepinSupportingText()
                let span = max(1, deadline.timeIntervalSince(start))
                ProgressView(value: min(1, max(0, now.timeIntervalSince(start) / span)))
                    .tint(ElsepinTheme.accent)
            } else {
                Text("Auto-stop is off").font(.title2.weight(.semibold))
                Text("Started at \(start, style: .time) · Stop manually when finished.").elsepinSupportingText()
            }
        }.padding(.vertical, 8)
    }

    private func durationPicker(_ title: String, id: String, selection: Binding<Int>, choices: [Int]) -> some View {
        Picker(title, selection: selection) {
            ForEach(choices, id: \.self) { minutes in
                Text(Self.duration(minutes)).tag(minutes)
            }
        }.pickerStyle(.menu).frame(minHeight: 44)
            .accessibilityIdentifier("safety." + id)
    }

    static func duration(_ minutes: Int) -> String {
        switch minutes {
        case 0: return "Off"
        case 30: return "30 minutes"
        case 60: return "1 hour"
        default: return "\(minutes / 60) hours"
        }
    }
}

private enum SafetyPresentation: String, Identifiable {
    case checkIn, deadline
    var id: String { rawValue }
}

/// The check-in may be dismissed. Its dismissal never moves the stop deadline.
struct SessionSafetyPresenter: ViewModifier {
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var preferences: SessionPreferences
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var privacy: AppPrivacyController
    let canPresent: Bool

    private var current: SafetyPresentation? {
        guard canPresent, privacy.canOpenContent, scenePhase == .active else { return nil }
        if session.autoStopTriggered { return .deadline }
        return session.checkInDue && session.hasSession ? .checkIn : nil
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: preferences.reminderMinutes) { _, _ in
                session.refreshSessionSafety(pairing: pairing)
            }
            .onChange(of: preferences.autoStopMinutes) { _, _ in
                session.refreshSessionSafety(pairing: pairing)
            }
            .sheet(item: Binding(get: { current }, set: { next in
                guard next == nil, let value = current else { return }
                if value == .deadline { session.autoStopTriggered = false }
                else { session.acknowledgeCheckIn() }
            })) { item in
                SessionSafetySheet(isCheckIn: item == .checkIn)
                    .presentationDetents([.height(265), .medium])
                    .presentationDragIndicator(.visible)
            }
    }
}

private struct SessionSafetySheet: View {
    let isCheckIn: Bool
    @EnvironmentObject private var session: SpoofSession
    @EnvironmentObject private var pairing: PairingStore
    @EnvironmentObject private var preferences: SessionPreferences
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if isCheckIn && !session.autoStopTriggered { checkIn }
                else { result }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22).padding(.top, 32).padding(.bottom, 16)
        }.scrollBounceBehavior(.basedOnSize)
            .background(ElsepinCanvas())
    }

    @ViewBuilder private var checkIn: some View {
        Label("Session check-in", systemImage: "clock").font(.subheadline.weight(.semibold))
            .foregroundStyle(ElsepinTheme.accent)
        Text("Keep simulating?").font(.title2.bold()).accessibilityIdentifier("safety.prompt")
        Group {
            if let deadline = session.autoStopDeadline {
                Text("Other apps may see your simulated location. Auto-stop stays set for \(deadline, style: .time).")
                    .accessibilityIdentifier("safety.limitTime")
            } else {
                Text("Auto-stop is off. Stop manually when you’re finished.")
                    .accessibilityIdentifier("safety.noLimit")
            }
        }.foregroundStyle(.secondary)
        HStack(spacing: 10) {
            Button {
                session.acknowledgeCheckIn()
                session.stop(pairing: pairing)
            } label: { Text("Stop now").frame(maxWidth: .infinity, minHeight: 46) }
                .buttonStyle(ElsepinActionStyle()).accessibilityIdentifier("safety.promptStop")
            Button { session.acknowledgeCheckIn() } label: {
                Text("Keep going").frame(maxWidth: .infinity, minHeight: 46)
            }.buttonStyle(ElsepinActionStyle(kind: .secondary)).accessibilityIdentifier("safety.keep")
        }.padding(.top, 4)
    }

    @ViewBuilder private var result: some View {
        Label("Auto-stop", systemImage: "timer").foregroundStyle(ElsepinTheme.accent)
        if session.isStopping {
            Text("Time limit reached").font(.title2.bold())
            Text("Movement has stopped. Waiting for the iPhone to confirm the clear request.")
            ProgressView()
        } else if session.clearUnconfirmed {
            Text("Location may still be simulated").font(.title2.bold())
            Text("Check your connection and retry.").foregroundStyle(.secondary)
            Button("Retry clear") { session.retryClear(pairing: pairing) }
                .buttonStyle(ElsepinActionStyle()).accessibilityIdentifier("safety.retry")
        } else {
            Text(session.stopResult == "Location cleared" ? "Simulation cleared" : "Time limit reached")
                .font(.title2.bold()).accessibilityIdentifier("safety.cleared")
            Text(session.stopResult == "Location cleared" ? "Your iPhone confirmed the clear request. Other apps may take a moment to refresh." : "This session ended before a location was sent.")
                .foregroundStyle(.secondary)
        }
        Button("Done") { dismiss() }.frame(maxWidth: .infinity, minHeight: 44)
    }
}
